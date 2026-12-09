import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/core/security/lock_screen.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Brand colours, fixed (the splash looks the same in light and dark, like a
/// launch image) and matched to the logo, which sits on white.
const _maroon = Color(0xFF7A1E1E);
const _gold = Color(0xFFE0A030);
const _ink = Color(0xFF2B1B12);

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  bool _navigated = false;

  /// Set when the account is signed in and asks for fingerprint/face.
  String? _lockedFor;

  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    _resolveDestination();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // With "reduce motion" on, show everything at once.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _intro.value = 1;
    } else if (!_intro.isAnimating && _intro.value == 0) {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _resolveDestination() async {
    final minSplash = Future<void>.delayed(const Duration(milliseconds: 2200));
    final authRepository = ref.read(authRepositoryProvider);
    // The saved session is restored asynchronously (a `/auth/me` call), so
    // wait for it rather than reading `currentUser` too early.
    final user = await authRepository.authStateChanges().first;

    String destination;
    if (user == null) {
      final prefs = await SharedPreferences.getInstance();
      final seenOnboarding = prefs.getBool('seen_onboarding') ?? false;
      destination = seenOnboarding ? RouteNames.login : RouteNames.onboarding;
    } else {
      final appUser = await authRepository.getUserDoc(user.uid);
      if (appUser == null) {
        // The saved session no longer resolves to a profile.
        await authRepository.signOut();
        destination = RouteNames.login;
      } else if (appUser.role == 'admin') {
        destination = RouteNames.adminDashboard;
      } else {
        destination =
            appUser.isSeller ? RouteNames.sellerDashboard : RouteNames.home;
      }
    }

    await minSplash;
    if (!mounted || _navigated) return;

    // Signed in and asking for fingerprint/face: check it before the app opens.
    if (user != null && await BiometricSettings.isEnabled()) {
      if (mounted) setState(() => _lockedFor = destination);
      return;
    }
    _go(destination);
  }

  void _go(String destination) {
    if (!mounted || _navigated) return;
    _navigated = true;
    context.go(destination);
  }

  @override
  Widget build(BuildContext context) {
    final lockedFor = _lockedFor;
    if (lockedFor != null) {
      return LockScreen(
        onUnlocked: () => _go(lockedFor),
        onUsePassword: () async {
          await ref.read(signOutActionProvider)();
          _go(RouteNames.login);
        },
      );
    }

    // Each part eases in a little after the last.
    Animation<double> step(double from, double to) => CurvedAnimation(
        parent: _intro, curve: Interval(from, to, curve: Curves.easeOutCubic));
    final logo = step(0.0, 0.5);
    final name = step(0.3, 0.7);
    final tagline = step(0.5, 0.9);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 3),
            FadeTransition(
              opacity: logo,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.82, end: 1).animate(logo),
                child: Image.asset('assests/icon.png',
                    width: 230, height: 230, semanticLabel: tr('Pooja Pasal')),
              ),
            ),
            const SizedBox(height: 18),
            FadeTransition(
              opacity: name,
              child: SlideTransition(
                position: Tween<Offset>(
                        begin: const Offset(0, 0.25), end: Offset.zero)
                    .animate(name),
                child: Text(tr('Namaste \u{1F64F}'),
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                        color: _maroon)),
              ),
            ),
            const SizedBox(height: 8),
            FadeTransition(
              opacity: tagline,
              child: Text(
                  tr('Everything for your puja, delivered with devotion'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14, color: _ink.withValues(alpha: 0.65))),
            ),
            const Spacer(flex: 3),
            const _GoldDots(),
            const SizedBox(height: 44),
          ],
        ),
      ),
    );
  }
}

/// Three gold dots that light up one after another: "loading".
class _GoldDots extends StatefulWidget {
  const _GoldDots();

  @override
  State<_GoldDots> createState() => _GoldDotsState();
}

class _GoldDotsState extends State<_GoldDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('Loading'),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _gold.withValues(
                      alpha: 0.25 + 0.75 * _glow((_c.value - i / 3) % 1)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 1 at the dot's turn, fading to 0 after it.
  double _glow(double t) => t < 0.35 ? 1 - t / 0.35 : 0;
}
