import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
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

  @override
  void initState() {
    super.initState();
    // After the first frame, so the screen is up behind the phone's prompt.
    SchedulerBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_checking) return;
    setState(() => _checking = true);
    final ok = await ref
        .read(biometricAuthenticatorProvider)
        .authenticate(tr('Unlock Pooja Pasal'));
    if (!mounted) return;
    setState(() => _checking = false);
    if (ok) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assests/icon.png', width: 160, height: 160),
                const SizedBox(height: 24),
                Text(tr('Pooja Pasal is locked'),
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2B1B12))),
                const SizedBox(height: 6),
                Text(tr('Use your fingerprint or face to continue'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.palette.muted)),
                const SizedBox(height: 28),
                SizedBox(
                  width: 260,
                  child: ElevatedButton.icon(
                    key: const ValueKey('unlock-button'),
                    onPressed: _checking ? null : _unlock,
                    icon: const Icon(Icons.fingerprint),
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

/// Wraps the whole app: locks it again after it has been in the background
/// for [biometricGracePeriod], if the user turned the setting on.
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
    if (state == AppLifecycleState.paused) {
      _leftAt = widget.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left != null &&
          widget.now().difference(left) >= biometricGracePeriod) {
        _lockIfNeeded();
      }
    }
  }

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
    return Stack(
      children: [
        widget.child,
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
