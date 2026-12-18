import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';

/// The settings switch (Profile, seller More).
class BiometricSwitch extends ConsumerWidget {
  const BiometricSwitch({super.key});

  /// No password needed: the user is signed in, so the server can give this
  /// phone a device token (Google and OTP accounts can use it too).
  Future<void> _turnOn(BuildContext context, WidgetRef ref) async {
    final email = ref.read(authRepositoryProvider).currentUser?.email;
    if (email == null) return;
    final result = await ref
        .read(biometricEnabledProvider.notifier)
        .turnOn(tr('Confirm to turn on biometric unlock'), email: email);
    if (!context.mounted) return;
    // Cancelling the phone's prompt is a choice, not an error.
    if (result == BiometricResult.cancelled) return;
    if (result == BiometricResult.lockedOut ||
        result == BiometricResult.notSetUp) {
      showMessage(context, tr(biometricResultMessage(result)!));
    } else if (result != BiometricResult.success) {
      showMessage(context, tr('Could not turn on biometric unlock'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(biometricEnabledProvider).value ?? false;
    return FutureBuilder<bool>(
      future: ref.read(biometricAuthenticatorProvider).isAvailable(),
      builder: (context, snapshot) {
        // Still checking the phone.
        if (snapshot.data == null) return const SizedBox.shrink();
        final supported = snapshot.data == true;
        return SwitchListTile(
          key: const ValueKey('biometric-switch'),
          secondary: const Icon(Icons.fingerprint),
          title: Text(tr('Unlock with fingerprint or face')),
          // Say why it can't be used instead of hiding it.
          subtitle: supported
              ? null
              : Text(tr(
                  'Set up a fingerprint, face or screen lock in your phone settings first.')),
          value: enabled,
          onChanged: !supported && !enabled
              ? null
              : (on) => on
                  ? _turnOn(context, ref)
                  : ref.read(biometricEnabledProvider.notifier).turnOff(),
        );
      },
    );
  }
}
