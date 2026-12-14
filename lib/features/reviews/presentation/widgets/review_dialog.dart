import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/reviews/presentation/providers/review_providers.dart';

/// Shows a star-rating + text review dialog for [item] on [orderId], and
/// submits it via [ReviewController] on confirm. Extracted out of
/// TrackOrderPage so the dialog itself is reusable and the page doesn't
/// carry review business logic.
Future<void> showReviewDialog(
  BuildContext context,
  WidgetRef ref, {
  required String orderId,
  required OrderItem item,
}) async {
  int rating = 5;
  final textController = TextEditingController();

  final submitted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: Text(tr('Review {0}', [item.name])),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (int i = 1; i <= 5; i++)
                      IconButton(
                        tooltip: tr('{0} stars', [i]),
                        onPressed: () => setDialogState(() => rating = i),
                        icon: Icon(
                          i <= rating ? Icons.star : Icons.star_border,
                          color: AppColors.accent,
                        ),
                      ),
                  ],
                ),
                TextField(
                  controller: textController,
                  maxLines: 3,
                  decoration: InputDecoration(
                      hintText: tr('Share your experience with this product')),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(tr('Cancel')),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(tr('Submit')),
              ),
            ],
          );
        },
      );
    },
  );

  if (submitted != true || !context.mounted) return;
  if (textController.text.trim().isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Please write a short review.'))));
    return;
  }

  try {
    await ref.read(reviewControllerProvider.notifier).submitReview(
          productId: item.productId,
          orderId: orderId,
          rating: rating,
          text: textController.text.trim(),
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('Thanks for your review!'))));
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
  }
}
