import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';

/// Asks "Log out?" and only then signs out and opens the login page.
/// [loginRoute] is where to go afterwards.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref,
    {String loginRoute = RouteNames.login}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Log out?')),
      content: Text(tr('You will need to sign in again to use your account.')),
      actions: [
        TextButton(
            key: const ValueKey('logout-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Cancel'))),
        TextButton(
            key: const ValueKey('logout-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child:
                Text(tr('Log out'), style: TextStyle(color: AppColors.error))),
      ],
    ),
  );
  if (ok != true) return;
  await ref.read(signOutActionProvider)();
  if (!context.mounted) return;
  context.go(loginRoute);
}
