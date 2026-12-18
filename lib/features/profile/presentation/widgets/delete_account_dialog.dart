import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';

/// Asks for the password, then permanently deletes the signed-in account
/// (required by the App Store and Play Store for apps with sign-up).
/// Returns true once the account is gone and the session has ended.
Future<bool> showDeleteAccountDialog(
    BuildContext context, WidgetRef ref) async {
  final password = TextEditingController();
  var deleting = false;
  String? error;

  final deleted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: Text(tr('Delete account?')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(
                  "This permanently deletes your account, saved addresses, cart and wishlist. Past orders are kept for our records without your name, and a seller's products are taken off sale. This can't be undone.")),
              const SizedBox(height: AppSpace.md),
              TextField(
                controller: password,
                obscureText: true,
                enabled: !deleting,
                decoration: InputDecoration(
                  labelText: tr('Enter your password to confirm'),
                  errorText: error,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed:
                deleting ? null : () => Navigator.pop(dialogContext, false),
            child: Text(tr('Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: deleting
                ? null
                : () async {
                    if (password.text.isEmpty) {
                      setState(() => error = tr('Enter your password'));
                      return;
                    }
                    setState(() {
                      deleting = true;
                      error = null;
                    });
                    try {
                      await ref
                          .read(deleteAccountActionProvider)(password.text);
                      if (!dialogContext.mounted) return;
                      Navigator.pop(dialogContext, true);
                    } catch (e) {
                      setState(() {
                        deleting = false;
                        error = friendlyErrorMessage(e);
                      });
                    }
                  },
            child: Text(deleting ? tr('Deleting…') : tr('Delete')),
          ),
        ],
      ),
    ),
  );
  password.dispose();
  return deleted ?? false;
}
