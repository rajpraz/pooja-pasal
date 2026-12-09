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

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with TickerProviderStateMixin {
  bool _navigated = false;

  /// Set when the account is signed in and asks for fingerprint/face.
  String? _lockedFor;

  late final AnimationController _ripples = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3200));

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
      _ripples.value = 0.3;
    } else if (!_intro.isAnimating && _intro.value == 0) {
      _intro.forward();
      _ripples.repeat();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _ripples.dispose();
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

    // Only on the first start-up check of this launch: later visits are the
    // router passing someone through right after they signed in.
    final firstCheck = !ref.read(startupCheckedProvider);
    ref.read(startupCheckedProvider.notifier).done();

    // Signed in and asking for fingerprint/face: check it before the app opens.
    if (firstCheck && user != null && await BiometricSettings.isEnabled()) {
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
    final logo = step(0.0, 0.55);
    final name = step(0.45, 0.85);

    return Scaffold(
      backgroundColor: _maroon,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 1.1,
            colors: [Color(0xFF9A2A2A), _maroon, Color(0xFF3F0D0D)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Gold rings spreading out like the sound of a temple bell.
                    Positioned.fill(child: _Ripples(_ripples)),
                    FadeTransition(
                      opacity: logo,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.7, end: 1).animate(logo),
                        child: Container(
                          width: 236,
                          height: 236,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(color: _gold, width: 3),
                            boxShadow: [
                              BoxShadow(
                                  color: _gold.withValues(alpha: 0.35),
                                  blurRadius: 40,
                                  spreadRadius: 4),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Image.asset('assests/icon.png',
                                fit: BoxFit.contain,
                                semanticLabel: tr('Pooja Pasal')),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              FadeTransition(
                opacity: name,
                child: SlideTransition(
                  position: Tween<Offset>(
                          begin: const Offset(0, 0.3), end: Offset.zero)
                      .animate(name),
                  child: Text(tr('Namaste \u{1F64F}'),
                      style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.5,
                          color: Color(0xFFFFE2A8))),
                ),
              ),
              const SizedBox(height: 10),
              FadeTransition(
                opacity: name,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                      tr('Everything for your puja, delivered with devotion'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 14, color: Color(0xCCFFFFFF))),
                ),
              ),
              const SizedBox(height: 36),
              const _GoldDots(),
              const SizedBox(height: 44),
            ],
          ),
        ),
      ),
    );
  }
}

/// Soft gold rings that grow and fade from the centre, one after another.
class _Ripples extends StatelessWidget {
  final Animation<double> progress;
  const _Ripples(this.progress);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: progress,
        builder: (context, _) =>
            CustomPaint(painter: _RipplePainter(progress.value)),
      );
}

class _RipplePainter extends CustomPainter {
  final double t;
  _RipplePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    const rings = 3;
    for (var i = 0; i < rings; i++) {
      final phase = (t + i / rings) % 1;
      final radius = 118 + phase * 150;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _gold.withValues(alpha: 0.5 * (1 - phase));
      canvas.drawCircle(centre, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t;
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
