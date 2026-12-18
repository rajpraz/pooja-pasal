import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';

// The calm, flat building blocks shared by the admin and seller dashboards:
// section titles, hairline cards, list rows and loading blocks.

/// Shared section title with optional accent bar and trailing action.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final bool accentBar;
  final EdgeInsetsGeometry? padding;

  const SectionTitle(
    this.text, {
    super.key,
    this.action,
    this.actionIcon,
    this.onAction,
    this.accentBar = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: padding ??
          const EdgeInsets.only(top: AppSpace.xxl, bottom: AppSpace.sm),
      child: Row(
        children: [
          if (accentBar) ...[
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
          ],
          Expanded(
            child: Text(text,
                style: AppText.heading(
                    accentBar ? AppText.title : AppText.subtitle,
                    color: colors.text)),
          ),
          if (action != null)
            // A real button: 44pt tall to tap, with feedback.
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: TextStyle(
                    fontSize: accentBar ? AppText.small : AppText.bodySmall,
                    fontWeight: accentBar ? FontWeight.w700 : FontWeight.w600),
              ),
              child: actionIcon == null
                  ? Text(action!)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(action!),
                        Icon(actionIcon, size: 16, color: colors.accent),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

/// A flat card: surface colour and a hairline border, no shadow.
class PlainCard extends StatelessWidget {
  final Widget child;

  const PlainCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.border),
      ),
      child: child,
    );
  }
}

/// One tappable row inside a card: optional leading, title, subtitle and a
/// trailing widget, with a chevron when it goes somewhere.
class PlainRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const PlainRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: AppSpace.md)
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: AppText.body,
                          fontWeight: FontWeight.w500,
                          color: colors.text)),
                  if (subtitle != null) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppText.small, color: colors.muted)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpace.sm),
              trailing!
            ],
            if (onTap != null) ...[
              const SizedBox(width: AppSpace.xs),
              Icon(Icons.chevron_right_rounded, size: 20, color: colors.muted),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rows in one card, split by hairlines starting [indent] from the left.
Widget plainRows(List<Widget> rows, {double indent = 14}) => PlainCard(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: indent),
            rows[i],
          ],
        ],
      ),
    );

/// A soft block shown where content is still loading.
class LoadingBlock extends StatelessWidget {
  final double height;

  const LoadingBlock({super.key, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.of(context).text.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    );
  }
}
