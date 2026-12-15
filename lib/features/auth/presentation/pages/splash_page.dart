import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_guards.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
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
  /// A shared link the app was opened with: a buyer goes there instead of
  /// Home once signed in (see `linkTarget`).
  final String? from;

  const SplashPage({super.key, this.from});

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
    final minSplash = Future<void>.delayed(const Duration(milliseconds: 1600));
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
        destination = appUser.isSeller
            ? RouteNames.sellerDashboard
            : linkTarget(widget.from) ?? RouteNames.home;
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
    final words = step(0.4, 0.9);

    Widget rise(Animation<double> a, Widget child) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position:
                Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
                    .animate(a),
            child: child,
          ),
        );

    return Scaffold(
      backgroundColor: _maroon,
      // Expanded to the whole screen: the body's constraints are loose, and
      // without this the backdrop (and everything on it) shrank to the
      // logo's width and sat left of centre.
      body: SizedBox.expand(
          child: DecoratedBox(
        // One soft pool of light behind the logo; the edges stay deep.
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.12),
            radius: 0.95,
            colors: [Color(0xFF8E2626), _maroon, Color(0xFF4A1111)],
            stops: [0, 0.5, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 5),
              // Logo with the bell-like rings around it.
              SizedBox(
                width: 300,
                height: 300,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(child: _Ripples(_ripples)),
                    FadeTransition(
                      opacity: logo,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.85, end: 1).animate(logo),
                        child: Container(
                          width: 176,
                          height: 176,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(
                                color: _gold.withValues(alpha: 0.9), width: 2),
                            boxShadow: [
                              BoxShadow(
                                  color: _gold.withValues(alpha: 0.22),
                                  blurRadius: 36,
                                  spreadRadius: 2),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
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
              const SizedBox(height: AppSpace.sm),
              rise(
                words,
                Text(tr('Namaste').toUpperCase(),
                    style: const TextStyle(
                        fontSize: AppText.small,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 4,
                        color: _gold)),
              ),
              const SizedBox(height: AppSpace.sm),
              rise(
                words,
                ConstrainedBox(
                  // Narrow enough to break into two balanced lines.
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Text(
                      tr('Everything for your puja, delivered with devotion'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: AppText.subtitle,
                          height: 1.4,
                          color: Color(0xE6FFF3DC))),
                ),
              ),
              const Spacer(flex: 6),
              const _LoadingLine(),
              const SizedBox(height: AppSpace.xxxl),
            ],
          ),
        ),
      )),
    );
  }
}

/// Two soft gold rings that grow out from the logo and fade, like the sound
/// of a temple bell.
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
    const rings = 2;
    for (var i = 0; i < rings; i++) {
      final phase = (t + i / rings) % 1;
      final radius = 90 + phase * 60;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _gold.withValues(alpha: 0.45 * (1 - phase));
      canvas.drawCircle(centre, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t;
}

/// A short gold line that sweeps while the app gets ready: quieter than a
/// spinner, and the one sign of "loading" on the splash.
class _LoadingLine extends StatelessWidget {
  const _LoadingLine();

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: tr('Loading'),
      child: SizedBox(
        width: 72,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: LinearProgressIndicator(
            // With "reduce motion" on: a still, half-filled line.
            value: still ? 0.5 : null,
            minHeight: 3,
            color: _gold,
            backgroundColor: Colors.white.withValues(alpha: 0.14),
          ),
        ),
      ),
    );
  }
}
