import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/reviews/domain/entities/review.dart';
import 'package:pooja_pasal/features/reviews/presentation/providers/review_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Admin review moderation — a bounded (most-recent-100) list, not the
/// whole `reviews` collection. Admins see who wrote each review and when
/// (buyers never see other buyers' names on product pages).
class AdminReviewsPage extends ConsumerWidget {
  const AdminReviewsPage({super.key});

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, Review review) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Delete this review?')),
        content: Text(tr(
            'The review will be permanently removed and the product\'s average rating will be recalculated. This cannot be undone.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Delete'), style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(reviewControllerProvider.notifier).deleteReview(review.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Review deleted.'))));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(adminRecentReviewsProvider);
    final isBusy = ref.watch(reviewControllerProvider).isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Review Moderation'))),
      body: reviewsAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load reviews'),
            error: err,
            onRetry: () => ref.invalidate(adminRecentReviewsProvider)),
        data: (reviews) {
          if (reviews.isEmpty) {
            return EmptyView(
              icon: Icons.rate_review_outlined,
              title: tr('No reviews yet'),
              subtitle: tr('Buyer reviews will show up here for moderation.'),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(adminRecentReviewsProvider),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: reviews.length,
              itemBuilder: (context, index) {
                final review = reviews[index];
                final product =
                    ref.watch(productProvider(review.productId)).value;
                final reviewer = review.buyerName.trim().isEmpty
                    ? tr('Deleted account')
                    : review.buyerName.trim();
                return AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: ProductImage(
                                  url: product?.image ?? '',
                                  category: product?.category ?? '',
                                  name: product?.name ?? ''),
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product?.name ?? tr('Product'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppSpace.xs),
                                Row(
                                  children: [
                                    for (var i = 0; i < 5; i++)
                                      Icon(
                                        i < review.rating
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        size: 16,
                                        color: AppColors.accent,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline,
                                color: AppColors.error),
                            tooltip: tr('Delete review'),
                            onPressed: isBusy
                                ? null
                                : () => _confirmDelete(context, ref, review),
                          ),
                        ],
                      ),
                      if (review.text.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpace.sm),
                        Text(review.text,
                            style: TextStyle(
                                fontSize: AppText.bodySmall,
                                height: 1.4,
                                color: AppColors.text)),
                      ],
                      const SizedBox(height: AppSpace.sm),
                      Divider(height: 1, color: AppColors.border),
                      const SizedBox(height: AppSpace.sm),
                      Row(
                        children: [
                          InitialAvatar(name: reviewer, size: 26),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: Text(
                              [
                                reviewer,
                                if (review.createdAt != null)
                                  timeAgo(review.createdAt)
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: AppText.small),
                            ),
                          ),
                          if (review.verifiedPurchase)
                            StatusPill(
                                label: tr('Verified Purchase'),
                                color: AppColors.success,
                                icon: Icons.verified_outlined),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
