import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/reviews/presentation/providers/review_providers.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';

/// Review list for a product's detail page — average rating + count comes
/// from `Product.ratingAverage`/`ratingCount` (maintained by the API), this
/// widget just lists the reviews themselves below it.
class ReviewList extends ConsumerWidget {
  final String productId;

  const ReviewList({super.key, required this.productId});

  String _timeAgo(DateTime? time) {
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 0) return tr('{0}d ago', [diff.inDays]);
    if (diff.inHours > 0) return tr('{0}h ago', [diff.inHours]);
    if (diff.inMinutes > 0) return tr('{0}m ago', [diff.inMinutes]);
    return tr('Just now');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(reviewsForProductProvider(productId));

    return reviewsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, st) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: ErrorView(
            compact: true,
            title: tr('Could not load reviews'),
            error: err,
            onRetry: () =>
                ref.invalidate(reviewsForProductProvider(productId))),
      ),
      data: (reviews) {
        if (reviews.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
                tr('No reviews yet. Be the first to review this product.'),
                style: TextStyle(color: AppColors.muted)),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: reviews
              .map((review) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < review.rating
                                      ? Icons.star
                                      : Icons.star_border,
                                  size: 14,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                            if (review.verifiedPurchase) ...[
                              const SizedBox(width: AppSpace.sm),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                    color: AppColors.success
                                        .withValues(alpha: 0.15),
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.xs)),
                                child: Text(tr('Verified Purchase'),
                                    style: TextStyle(
                                        fontSize: AppText.micro,
                                        color: AppColors.success)),
                              ),
                            ],
                            const Spacer(),
                            Text(_timeAgo(review.createdAt),
                                style: TextStyle(
                                    fontSize: AppText.caption,
                                    color: AppColors.muted)),
                          ],
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(review.text,
                            style:
                                const TextStyle(fontSize: AppText.bodySmall)),
                        if (review.images.isNotEmpty) ...[
                          const SizedBox(height: AppSpace.sm),
                          ReviewPhotos(review.images),
                        ],
                      ],
                    ),
                  ))
              .toList(),
        );
      },
    );
  }
}

/// A review's photos as small tiles; a tap opens them full screen.
class ReviewPhotos extends StatelessWidget {
  final List<String> urls;
  const ReviewPhotos(this.urls, {super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (var i = 0; i < urls.length; i++)
        InkWell(
          key: ValueKey('review-photo-$i'),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => Dialog.fullscreen(
              backgroundColor: Colors.black,
              child: Stack(children: [
                PageView(
                  controller: PageController(initialPage: i),
                  children: [
                    for (final url in urls)
                      InteractiveViewer(
                        child: Center(child: ProductImage(url: url)),
                      ),
                  ],
                ),
                SafeArea(
                  child: IconButton(
                    tooltip: tr('Close'),
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ]),
            ),
          ),
          child: ProductImage(
              url: urls[i],
              width: 64,
              height: 64,
              borderRadius: BorderRadius.circular(AppRadius.sm)),
        ),
    ]);
  }
}
