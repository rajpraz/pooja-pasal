import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';

/// Covers the app until the fingerprint or face is accepted. Asks by itself
/// when it appears, and again on tap if the user cancelled.
class LockScreen extends ConsumerStatefulWidget {
  /// Called once the user passes the check.
  final VoidCallback onUnlocked;

  /// Called when the user would rather sign in with their password.
  final Future<void> Function() onUsePassword;

  const LockScreen(
      {super.key, required this.onUnlocked, required this.onUsePassword});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _checking = false;
  BiometricKind _kind = BiometricKind.fingerprint;

  /// Why the last check didn't unlock (locked out, not set up), if worth
  /// saying. Shown on the screen: a snackbar would sit under the cover.
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(biometricAuthenticatorProvider).kind().then((kind) {
      if (mounted) setState(() => _kind = kind);
    });
    // After the first frame, so the screen is up behind the phone's prompt.
    SchedulerBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final result = await ref
        .read(biometricAuthenticatorProvider)
        .check(tr('Unlock Pooja Pasal'));
    if (!mounted) return;
    final message = biometricResultMessage(result);
    setState(() {
      _checking = false;
      _error = message == null ? null : tr(message);
    });
    if (result == BiometricResult.success) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assests/icon.png', width: 160, height: 160),
                const SizedBox(height: AppSpace.xxl),
                Text(tr('Pooja Pasal is locked'),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text)),
                const SizedBox(height: AppSpace.sm),
                Text(tr(biometricPromptText(_kind)),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted)),
                if (_error != null) ...[
                  const SizedBox(height: AppSpace.md),
                  Text(_error!,
                      key: const ValueKey('lock-error'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.error, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: AppSpace.xxl),
                SizedBox(
                  width: 260,
                  child: ElevatedButton.icon(
                    key: const ValueKey('unlock-button'),
                    onPressed: _checking ? null : _unlock,
                    icon: Icon(biometricIcon(_kind)),
                    label: Text(tr('Unlock')),
                  ),
                ),
                TextButton(
                  key: const ValueKey('use-password'),
                  onPressed: widget.onUsePassword,
                  child: Text(tr('Sign out and use password')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The line under "Pooja Pasal is locked", named the way the phone names it.
String biometricPromptText(BiometricKind kind) {
  final apple = defaultTargetPlatform == TargetPlatform.iOS;
  switch (kind) {
    case BiometricKind.face:
      return apple ? 'Use Face ID to continue' : 'Use your face to continue';
    case BiometricKind.fingerprint:
      return apple
          ? 'Use Touch ID to continue'
          : 'Use your fingerprint to continue';
    case BiometricKind.deviceLock:
      return "Use your phone's screen lock to continue";
    case BiometricKind.none:
      return 'Use your fingerprint or face to continue';
  }
}

IconData biometricIcon(BiometricKind kind) => switch (kind) {
      BiometricKind.face => Icons.face_retouching_natural,
      BiometricKind.deviceLock => Icons.lock_outline,
      _ => Icons.fingerprint,
    };

/// Shown over the app while it isn't in front, so the phone's recent-apps
/// preview shows the logo instead of the user's orders or address.
class PrivacyCover extends StatelessWidget {
  const PrivacyCover({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('privacy-cover'),
      color: AppColors.background,
      child: Center(
          child: Image.asset('assests/icon.png', width: 120, height: 120)),
    );
  }
}

/// Wraps the whole app: locks it again after it has been in the background
/// for [biometricGracePeriod], if the user turned the setting on. While the
/// setting is on, it also hides the app behind [PrivacyCover] whenever the
/// app leaves the front (app switcher, another app on top).
class BiometricGate extends ConsumerStatefulWidget {
  final Widget child;

  /// The time source; tests swap it to "wait" a minute instantly.
  final DateTime Function() now;

  const BiometricGate(
      {super.key, required this.child, this.now = DateTime.now});

  @override
  ConsumerState<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends ConsumerState<BiometricGate>
    with WidgetsBindingObserver {
  DateTime? _leftAt;
  bool _covered = false;

  /// Whether the lock was on when the app left the front.
  bool _wasProtecting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final protecting = _protecting;
    if (state == AppLifecycleState.paused) _wasProtecting = protecting;
    final cover = state != AppLifecycleState.resumed && protecting;
    if (cover != _covered) setState(() => _covered = cover);
    if (state == AppLifecycleState.paused) {
      _leftAt = widget.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left != null &&
          widget.now().difference(left) >= biometricGracePeriod) {
        if (_wasProtecting) {
          // Known to be on: lock in this same frame, so the app's content
          // never shows between the cover going and the lock coming.
          ref.read(appLockedProvider.notifier).lock();
        } else {
          _lockIfNeeded();
        }
      }
    }
  }

  /// Signed in with the lock on: the app is worth hiding.
  bool get _protecting =>
      ref.read(authStateProvider).value != null &&
      (ref.read(biometricEnabledProvider).value ?? false);

  Future<void> _lockIfNeeded() async {
    final signedIn = ref.read(authStateProvider).value != null;
    if (signedIn && await BiometricSettings.isEnabled() && mounted) {
      ref.read(appLockedProvider.notifier).lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockedProvider);
    // Kept subscribed, so "is someone signed in?" is always up to date.
    ref.watch(authStateProvider);
    // Loaded up front, so the cover can decide instantly when the app
    // leaves the front (there is no time to wait for storage then).
    ref.watch(biometricEnabledProvider);
    return Stack(
      children: [
        // While locked, screen readers and taps must not reach the app
        // underneath (its orders and address are still there).
        ExcludeSemantics(
          excluding: locked,
          child: IgnorePointer(ignoring: locked, child: widget.child),
        ),
        if (_covered && !locked) const Positioned.fill(child: PrivacyCover()),
        if (locked)
          Positioned.fill(
            child: LockScreen(
              onUnlocked: () => ref.read(appLockedProvider.notifier).unlock(),
              onUsePassword: () async {
                await ref.read(signOutActionProvider)();
                ref.read(appLockedProvider.notifier).unlock();
              },
            ),
          ),
      ],
    );
  }
}
