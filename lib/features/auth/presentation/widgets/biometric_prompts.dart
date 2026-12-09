import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/security/biometric_lock.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';

/// Asks for the password the saved login needs (the Profile switch has none
/// at hand). Null when declined.
Future<String?> _askPassword(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Log in with fingerprint too?')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr(
              'Enter your password once. It is kept safely on this phone, so after logging out you can log in with your fingerprint or face.')),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('save-login-password'),
            controller: controller,
            obscureText: true,
            decoration: InputDecoration(hintText: tr('Enter your password')),
            onSubmitted: (v) => Navigator.pop(dialogContext, v.trim()),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr('Not now'))),
        FilledButton(
            key: const ValueKey('save-login-confirm'),
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(tr('Save'))),
      ],
    ),
  );
}

/// The settings switch (Profile, seller More).
class BiometricSwitch extends ConsumerWidget {
  const BiometricSwitch({super.key});

  Future<void> _turnOn(BuildContext context, WidgetRef ref) async {
    final auth = ref.read(authRepositoryProvider);
    final email = auth.currentUser?.email;
    if (email == null) return;
    // Password first: right after the fingerprint sheet closes, Android won't
    // open the keyboard for a dialog.
    final password = await _askPassword(context);
    if (password == null || password.isEmpty || !context.mounted) return;
    try {
      // A wrong password would be saved and only fail later: check it now.
      await auth.signIn(email: email, password: password);
    } on AuthException catch (e) {
      if (context.mounted) showMessage(context, e.message);
      return;
    }
    final on = await ref.read(biometricEnabledProvider.notifier).turnOn(
        tr('Confirm to turn on biometric unlock'),
        email: email,
        password: password);
    if (!on && context.mounted) {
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
