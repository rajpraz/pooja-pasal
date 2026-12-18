import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';

/// Small icon+value+label stat tile used on dashboard grids (seller,
/// admin). Extracted so both dashboards share one implementation instead
/// of duplicating the same widget tree.
class StatCard extends StatelessWidget {
  /// Height grids should give each card (padding + value + label, with
  /// headroom for larger system fonts).
  static const double height = 84;

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(icon, color: color ?? colors.primary, size: 20),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppText.title,
                        fontWeight: FontWeight.bold,
                        color: colors.text)),
                Text(label,
                    style: TextStyle(
                        fontSize: AppText.caption, color: colors.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
