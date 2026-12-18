import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/products/presentation/widgets/product_card.dart';

/// Up to 10 same-category products, excluding the one being viewed,
/// fetched with the API's category filter.
class RelatedProductsRow extends ConsumerWidget {
  final Product current;

  const RelatedProductsRow({super.key, required this.current});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (current.category.isEmpty) return const SizedBox.shrink();
    final productsAsync = ref.watch(productsWhereProvider((
      category: current.category,
      festival: null,
      exclude: current.id,
      max: 10
    )));

    return productsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (err, st) => const SizedBox.shrink(),
      data: (related) {
        if (related.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('You may also like'),
                style: TextStyle(
                    fontFamily: AppText.headingFamily,
                    fontFamilyFallback: AppText.headingFallback,
                    fontSize: AppText.subtitle,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text)),
            const SizedBox(height: AppSpace.sm),
            SizedBox(
              height: ProductCard.heightFor(150,
                  textScale: MediaQuery.textScalerOf(context).scale(1)),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: related.length,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpace.md),
                itemBuilder: (context, index) => SizedBox(
                    width: 150, child: ProductCard(product: related[index])),
              ),
            ),
          ],
        );
      },
    );
  }
}
