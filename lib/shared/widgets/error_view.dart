import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/shared/widgets/state_badge.dart';

/// Load-failure state: what failed, why (in words a shopper understands,
/// never a raw exception), and a "Try again" button when [onRetry] is given.
///
/// Connection problems get their own icon and hint, since they are by far
/// the most common cause and the fix is on the user's side.
class ErrorView extends StatelessWidget {
  /// What failed, e.g. "Could not load orders".
  final String title;
  final Object error;
  final VoidCallback? onRetry;

  /// Smaller, inline variant for a section inside a page.
  final bool compact;

  const ErrorView({
    super.key,
    required this.title,
    required this.error,
    this.onRetry,
    this.compact = false,
  });

  bool get _isOffline {
    final e = error;
    return e is AppFunctionException &&
        (e.code == 'unavailable' || e.code == 'deadline-exceeded');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final message = friendlyErrorMessage(error);
    final retry = onRetry == null
        ? null
        : OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(tr('Try again')),
          );

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpace.xs),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.muted)),
            if (retry != null) ...[const SizedBox(height: AppSpace.sm), retry],
          ],
        ),
      );
    }

    final body = Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StateBadge(
              icon: _isOffline
                  ? Icons.wifi_off_rounded
                  : Icons.error_outline_rounded,
              color: colors.muted),
          const SizedBox(height: AppSpace.lg),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: AppText.title, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpace.sm),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.muted)),
          if (retry != null) ...[const SizedBox(height: AppSpace.xl), retry],
        ],
      ),
    );
    // Scroll only when there's a height to scroll within; inside another
    // scrolling column a nested scroll view would have unbounded height.
    return LayoutBuilder(
      builder: (context, constraints) => Center(
        child: constraints.hasBoundedHeight
            ? SingleChildScrollView(child: body)
            : body,
      ),
    );
  }
}
