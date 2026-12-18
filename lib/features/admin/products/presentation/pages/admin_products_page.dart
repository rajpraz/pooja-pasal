import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';
import 'package:pooja_pasal/core/widgets/curvy_nav_bar.dart';
import 'package:pooja_pasal/core/widgets/product_image.dart';
import 'package:pooja_pasal/features/admin/products/presentation/providers/admin_product_filter_provider.dart';
import 'package:pooja_pasal/features/admin/shared/admin_bottom_nav.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Product moderation: view/filter every product (active + inactive, all
/// sellers) and activate/deactivate, via the same
/// `ProductRepository.updateProduct` sellers use on their own products —
/// the API lets admins manage any product. Deliberately does NOT support
/// reassigning a product's seller.
class AdminProductsPage extends ConsumerStatefulWidget {
  final AdminProductFilter? initialFilter;
  final String? routeUri;

  const AdminProductsPage({super.key, this.initialFilter, this.routeUri});

  @override
  ConsumerState<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends ConsumerState<AdminProductsPage> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    _syncInitialFilter();
  }

  @override
  void didUpdateWidget(AdminProductsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.routeUri != oldWidget.routeUri) {
      _syncInitialFilter();
    }
  }

  void _syncInitialFilter() {
    final filter = widget.initialFilter;
    if (filter != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(adminProductFilterProvider.notifier).set(filter);
        }
      });
    }
  }

  bool _search(Product p) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${p.name} ${p.sellerName} ${p.category}'.toLowerCase().contains(q);
  }

  bool _matches(Product p, AdminProductFilter filter) {
    switch (filter) {
      case AdminProductFilter.all:
        return true;
      case AdminProductFilter.active:
        return p.isActive;
      case AdminProductFilter.inactive:
        return !p.isActive;
      case AdminProductFilter.lowStock:
        return p.isLowStock || p.isOutOfStock;
    }
  }

  String _label(AdminProductFilter f) => switch (f) {
        AdminProductFilter.all => tr('All'),
        AdminProductFilter.active => tr('Active'),
        AdminProductFilter.inactive => tr('Inactive'),
        AdminProductFilter.lowStock => tr('Low stock'),
      };

  Future<void> _toggleActive(
      BuildContext context, WidgetRef ref, Product product) async {
    final activating = !product.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
            activating ? tr('Reactivate product?') : tr('Deactivate product?')),
        content: Text(activating
            ? tr('"{0}" will be visible to buyers again.', [product.name])
            : tr('"{0}" will be hidden from buyers immediately.',
                [product.name])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(activating ? tr('Reactivate') : tr('Deactivate'),
                style: TextStyle(
                    color: activating ? AppColors.success : AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(productRepositoryProvider)
          .updateProduct(product.id, {'isActive': activating});
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(activating
                ? tr('Product reactivated.')
                : tr('Product deactivated.'))),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
    }
  }

  void _showDetail(BuildContext context, WidgetRef ref, Product product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(product.name,
                style: const TextStyle(
                    fontSize: AppText.title, fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpace.sm),
            Text(
                tr('Rs.{0} • Stock: {1} • {2}',
                    [amount(product.price), product.stock, product.category]),
                style: TextStyle(color: AppColors.muted)),
            if (product.sellerName.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Text(tr('Sold by {0}', [product.sellerName]),
                  style: TextStyle(color: AppColors.muted)),
            ],
            const SizedBox(height: AppSpace.sm),
            Text(product.description.isEmpty
                ? tr('No description.')
                : product.description),
            const SizedBox(height: AppSpace.lg),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _toggleActive(context, ref, product);
                },
                style: OutlinedButton.styleFrom(
                    foregroundColor:
                        product.isActive ? AppColors.error : AppColors.success),
                child: Text(
                    product.isActive ? tr('Deactivate') : tr('Reactivate')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(adminAllProductsProvider);
    final filter = ref.watch(adminProductFilterProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(tr('Products'))),
      extendBody: true,
      bottomNavigationBar: BottomNavShellScope.hasShell(context)
          ? null
          : const AdminBottomNav(currentIndex: 2),
      body: productsAsync.when(
        loading: () => const LoadingView(),
        error: (err, st) => ErrorView(
            title: tr('Could not load products'),
            error: err,
            onRetry: () => ref.invalidate(adminAllProductsProvider)),
        data: (allProducts) {
          final searched = allProducts.where(_search).toList();
          final filtered = searched.where((p) => _matches(p, filter)).toList();
          return Column(
            children: [
              AdminSearchField(
                hint: tr('Search products or shops'),
                onChanged: (v) => setState(() => _query = v),
              ),
              AdminFilterChips<AdminProductFilter>(
                values: AdminProductFilter.values,
                selected: filter,
                label: _label,
                count: (f) => searched.where((p) => _matches(p, f)).length,
                onSelected: (f) =>
                    ref.read(adminProductFilterProvider.notifier).set(f),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyView(
                        icon: _query.isEmpty
                            ? Icons.inventory_2_outlined
                            : Icons.search_off,
                        title: _query.isEmpty
                            ? tr('No {0} products',
                                [_label(filter).toLowerCase()])
                            : tr('No products match "{0}"', [_query.trim()]),
                        subtitle: tr('Try a different filter.'),
                      )
                    : RefreshIndicator(
                        onRefresh: () async =>
                            ref.invalidate(adminAllProductsProvider),
                        child: ListView.builder(
                          padding: EdgeInsets.fromLTRB(
                              16, 6, 16, 24 + CurvyNavBar.clearance(context)),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final product = filtered[index];
                            return _ProductRow(
                              product: product,
                              onTap: () => _showDetail(context, ref, product),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const _ProductRow({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final stockColor = product.isOutOfStock
        ? AppColors.error
        : product.isLowStock
            ? AppColors.festivalRose
            : AppColors.success;
    final stockText = product.isOutOfStock
        ? tr('Out of stock')
        : product.isLowStock
            ? tr('{0} left', [product.stock])
            : tr('{0} in stock', [product.stock]);
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: SizedBox(
              width: 60,
              height: 60,
              child: ProductImage(
                  url: product.image,
                  category: product.category,
                  name: product.name),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: AppColors.text)),
                const SizedBox(height: AppSpace.xxs),
                Text(
                    [
                      if (product.sellerName.isNotEmpty) product.sellerName,
                      if (product.category.isNotEmpty) product.category,
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.muted, fontSize: AppText.small)),
                const SizedBox(height: AppSpace.sm),
                Row(
                  children: [
                    Text(formatRs(product.price),
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.text)),
                    const SizedBox(width: AppSpace.sm),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                          color: stockColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Flexible(
                      child: Text(stockText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: stockColor,
                              fontSize: AppText.small,
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          StatusPill(
            label: product.isActive ? tr('LIVE') : tr('HIDDEN'),
            color: product.isActive ? AppColors.success : AppColors.muted,
          ),
        ],
      ),
    );
  }
}
