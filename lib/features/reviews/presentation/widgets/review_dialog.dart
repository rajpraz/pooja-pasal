import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/upload_service.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';
import 'package:pooja_pasal/features/reviews/presentation/providers/review_providers.dart';

/// Shows a star-rating + text review dialog for [item] on [orderId], and
/// submits it via [ReviewController] on confirm. Extracted out of
/// TrackOrderPage so the dialog itself is reusable and the page doesn't
/// carry review business logic.
/// A review can carry a few photos of the item as it arrived.
const _maxPhotos = 3;

Future<void> showReviewDialog(
  BuildContext context,
  WidgetRef ref, {
  required String orderId,
  required OrderItem item,
}) async {
  int rating = 5;
  final textController = TextEditingController();
  final photos = <File>[];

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
                const SizedBox(height: AppSpace.md),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final photo in photos)
                    Stack(clipBehavior: Clip.none, children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(photo,
                            width: 56, height: 56, fit: BoxFit.cover),
                      ),
                      Positioned(
                        right: -10,
                        top: -10,
                        child: IconButton(
                          tooltip: tr('Remove'),
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.cancel, size: 20),
                          onPressed: () =>
                              setDialogState(() => photos.remove(photo)),
                        ),
                      ),
                    ]),
                  if (photos.length < _maxPhotos)
                    OutlinedButton.icon(
                      key: const ValueKey('review-add-photo'),
                      onPressed: () async {
                        final picked = await ImagePicker().pickMultiImage(
                            maxWidth: 1600,
                            maxHeight: 1600,
                            imageQuality: 80,
                            limit: _maxPhotos - photos.length);
                        setDialogState(() => photos.addAll(picked
                            .take(_maxPhotos - photos.length)
                            .map((x) => File(x.path))));
                      },
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: Text(tr('Add photos')),
                    ),
                ]),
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
    final images = photos.isEmpty
        ? const <String>[]
        : await ref
            .read(uploadServiceProvider)
            .uploadImages(photos, folder: UploadFolders.reviewImages);
    await ref.read(reviewControllerProvider.notifier).submitReview(
          productId: item.productId,
          orderId: orderId,
          rating: rating,
          text: textController.text.trim(),
          images: images,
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
