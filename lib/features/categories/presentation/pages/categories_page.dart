import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/app_bottom_nav.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/categories/domain/entities/category.dart';
import 'package:pooja_pasal/features/categories/presentation/providers/category_providers.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Category grid (active categories, admin-managed). Product counts come
/// with the category list from the API, so no catalog download is needed.
class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  /// The category's own photo when an admin uploaded one, else its badge.
  Widget _buildImage(Category category) {
    final badge = CategoryBadge(category: category.name, size: 52);
    if (category.imageUrl.isEmpty) return badge;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Image.network(category.imageUrl,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => badge),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: colors.background,
      extendBody: true,
      appBar: AppBar(
        title: Text(tr('Categories')),
      ),
      body: Refreshable(
          onRefresh: () async {
            ref.invalidate(categoriesProvider);
          },
          child: categoriesAsync.when(
            loading: () => const LoadingView(),
            error: (err, st) => ErrorView(
                title: tr('Could not load categories'),
                error: err,
                onRetry: () => ref.invalidate(categoriesProvider)),
            data: (categories) {
              if (categories.isEmpty) {
                return EmptyView(
                  icon: Icons.grid_view_outlined,
                  title: tr('No categories yet'),
                  subtitle:
                      tr('Check back soon — we\'re still setting these up.'),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  padding: EdgeInsets.only(
                      top: 16, bottom: 16 + CurvyNavBar.clearance(context)),
                  itemCount: categories.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    // Tall enough for the icon, two lines of name and the
                    // count on a 320pt-wide phone (and in Nepali).
                    mainAxisExtent: 140,
                  ),
                  itemBuilder: (context, index) {
                    final Category category = categories[index];
                    final count = category.productCount ?? 0;
                    return GestureDetector(
                      onTap: () => context
                          .push(RouteNames.categoryProductsPath(category.name)),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: colors.border),
                        ),
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildImage(category),
                            const SizedBox(height: 10),
                            Text(
                              tr(category.name),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppText.small,
                                fontWeight: FontWeight.w600,
                                color: colors.text,
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(height: 2),
                              Text(
                                  tr('{0} item{1}',
                                      [count, count == 1 ? '' : 's']),
                                  style: TextStyle(
                                      fontSize: AppText.micro,
                                      color: colors.muted)),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          )),
      bottomNavigationBar: BottomNavShellScope.hasShell(context)
          ? null
          : const AppBottomNav(currentIndex: 1),
    );
  }
}

class CategoryProductsPage extends ConsumerWidget {
  final String category;

  const CategoryProductsPage({super.key, required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final ProductQuery query =
        (category: category, festival: null, exclude: null, max: null);
    final productsAsync = ref.watch(productsWhereProvider(query));

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(tr(category)),
      ),
      body: productsAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load products'),
            error: err,
            onRetry: () => ref.invalidate(productsWhereProvider(query))),
        data: (products) {
          final items = products;

          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.search_off, size: 58, color: colors.muted),
                  const SizedBox(height: 12),
                  Text(tr('No items found for this category'),
                      style: TextStyle(color: colors.muted)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final product = items[index];
              return GestureDetector(
                onTap: () =>
                    context.push(RouteNames.productDetailPath(product.id)),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(AppRadius.lg),
                          bottomLeft: Radius.circular(AppRadius.lg),
                        ),
                        child: product.image.isEmpty
                            ? Container(
                                width: 110,
                                height: 110,
                                color: colors.card,
                                child: Icon(Icons.temple_hindu,
                                    color: colors.primary),
                              )
                            : Image.network(
                                product.image,
                                width: 110,
                                height: 110,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 110,
                                  height: 110,
                                  color: colors.card,
                                  child: Icon(Icons.temple_hindu,
                                      color: colors.primary),
                                ),
                              ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(product.name,
                                  style: const TextStyle(
                                    fontSize: AppText.subtitle,
                                    fontWeight: FontWeight.bold,
                                  )),
                              const SizedBox(height: 8),
                              Text(product.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: colors.muted,
                                      fontSize: AppText.bodySmall)),
                              const SizedBox(height: 8),
                              Text(tr('Rs.{0}', [amount(product.price)]),
                                  style: TextStyle(
                                      fontSize: AppText.body,
                                      fontWeight: FontWeight.bold,
                                      color: colors.primary)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
