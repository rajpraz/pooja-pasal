import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';

/// The round icon at the top of empty and error states: a flat tinted
/// circle, so every "nothing here" and "something went wrong" screen looks
/// like part of the same app.
class StateBadge extends StatelessWidget {
  final IconData icon;

  /// Tint and icon colour; the accent by default, muted for problems.
  final Color? color;

  final double size;

  const StateBadge({super.key, required this.icon, this.color, this.size = 88});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.of(context).accentStrong;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          shape: BoxShape.circle, color: c.withValues(alpha: 0.10)),
      child: Icon(icon, size: size * 0.45, color: c),
    );
  }
}
