import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/products/data/datasources/product_remote_data_source.dart';
import 'package:pooja_pasal/features/products/data/repositories/product_repository_impl.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/domain/entities/product_page.dart';
import 'package:pooja_pasal/features/products/domain/repositories/product_repository.dart';

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepositoryImpl(
      ProductRemoteDataSource(ref.watch(apiClientProvider)));
});

/// Which products a [productsWhereProvider] list shows. Records compare by
/// value, so the same filters share one live list.
typedef ProductQuery = ({
  String? category,
  String? festival,
  String? exclude,
  int? max
});

/// Products on sale filtered by the API (category page, festival
/// collection, related products) — only the matching rows are downloaded.
final productsWhereProvider =
    StreamProvider.autoDispose.family<List<Product>, ProductQuery>((ref, q) {
  return ref.watch(productRepositoryProvider).streamActiveProducts(
      category: q.category,
      festival: q.festival,
      exclude: q.exclude,
      max: q.max);
});

final sellerProductsProvider =
    StreamProvider.family<List<Product>, String>((ref, sellerId) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(productRepositoryProvider).streamSellerProducts(sellerId);
});

/// Single-product lookup by ID, used by product detail/edit routes so
/// navigation only has to carry a productId, not a whole `Product`.
final productProvider =
    FutureProvider.autoDispose.family<Product?, String>((ref, productId) {
  return ref.watch(productRepositoryProvider).getProduct(productId);
});

/// A single bounded first page — Home's "featured" teaser section, which
/// only ever shows a handful of products and links out to `/products`
/// (backed by `productListControllerProvider`) for the real paginated
/// browse. Avoids Home paying for a full catalog download
/// just to show 8-12 cards.
final homeFeaturedProductsProvider =
    FutureProvider.autoDispose<ProductPage>((ref) {
  return ref
      .watch(productRepositoryProvider)
      .fetchActiveProductsPage(limit: 10);
});

/// Admin-only: every product (active/inactive), for the admin product
/// moderation list.
final adminAllProductsProvider = StreamProvider<List<Product>>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(productRepositoryProvider).streamAllProductsForAdmin();
});
