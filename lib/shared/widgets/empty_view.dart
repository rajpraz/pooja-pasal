import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/shared/widgets/state_badge.dart';

/// Reusable icon + title + subtitle empty state, factored out of the
/// near-identical pattern previously repeated in order history, seller
/// orders, wishlist, and addresses pages.
class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StateBadge(icon: icon),
            const SizedBox(height: AppSpace.lg),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: AppText.title, fontWeight: FontWeight.w600)),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpace.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(subtitle!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.muted, height: 1.4)),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpace.xl),
              FilledButtonTheme(
                data: FilledButtonThemeData(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accentStrong,
                    foregroundColor: colors.onAccent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14),
                  ),
                ),
                child: action!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
