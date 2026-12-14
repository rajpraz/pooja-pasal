import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/products/domain/entities/product_page.dart';
import 'package:pooja_pasal/features/products/domain/entities/product_sort.dart';

abstract class ProductRepository {
  /// Products on sale matching the filters (all when none), newest first.
  Stream<List<Product>> streamActiveProducts(
      {String? category, String? festival, String? exclude, int? max});

  Future<ProductPage> fetchActiveProductsPage({
    Object? startAfter,
    int limit = 20,
    ProductSort sort = ProductSort.newest,
  });

  Stream<List<Product>> streamSellerProducts(String sellerId);

  /// Admin-only: every product regardless of `isActive`/seller, most
  /// recent first, bounded (not the whole table).
  Stream<List<Product>> streamAllProductsForAdmin({int limit});

  Future<Product?> getProduct(String productId);

  /// Server-side search over name, category, festival and description,
  /// name matches first.
  Future<List<Product>> search(String query);

  Future<String> addProduct(Product product);

  Future<void> updateProduct(String productId, Map<String, dynamic> updates);

  /// Adds (or with a negative [delta], removes) stock, e.g. a restock.
  Future<void> adjustStock(String productId, int delta);

  Future<void> deleteProduct(String productId);
}
