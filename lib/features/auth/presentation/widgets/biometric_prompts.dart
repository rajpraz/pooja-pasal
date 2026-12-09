import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';

/// Right after signing in, once per phone: "unlock with fingerprint/face?"
/// Does nothing on phones without one, or if the user already decided.
Future<void> offerBiometricUnlock(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final auth = container.read(biometricAuthenticatorProvider);
  if (await BiometricSettings.wasOffered() ||
      await BiometricSettings.isEnabled() ||
      !await auth.isAvailable()) {
    return;
  }
  await BiometricSettings.markOffered();
  if (!context.mounted) return;
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Unlock with fingerprint or face?')),
      content: Text(tr(
          'Skip typing your password. Pooja Pasal will ask for your fingerprint or face when you open the app. You can change this in Profile.')),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Not now'))),
        FilledButton(
            key: const ValueKey('enable-biometric'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Turn on'))),
      ],
    ),
  );
  if (yes != true) return;
  final on = await container
      .read(biometricEnabledProvider.notifier)
      .turnOn(tr('Confirm to turn on biometric unlock'));
  if (context.mounted && on) {
    showMessage(context, tr('Biometric unlock is on'));
  }
}

/// The settings switch (Profile, seller More).
class BiometricSwitch extends ConsumerWidget {
  const BiometricSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(biometricEnabledProvider).value ?? false;
    return FutureBuilder<bool>(
      future: ref.read(biometricAuthenticatorProvider).isAvailable(),
      builder: (context, snapshot) {
        // Not on this phone (or not known yet): nothing to switch.
        if (snapshot.data != true) return const SizedBox.shrink();
        return SwitchListTile(
          key: const ValueKey('biometric-switch'),
          secondary: const Icon(Icons.fingerprint),
          title: Text(tr('Unlock with fingerprint or face')),
          value: enabled,
          onChanged: (on) async {
            final notifier = ref.read(biometricEnabledProvider.notifier);
            if (!on) return notifier.turnOff();
            final ok = await notifier
                .turnOn(tr('Confirm to turn on biometric unlock'));
            if (!ok && context.mounted) {
              showMessage(context, tr('Could not turn on biometric unlock'));
            }
          },
        );
      },
    );
  }
}
