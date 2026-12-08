import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';

class ShopRemoteDataSource {
  ShopRemoteDataSource(this._api);

  final ApiClient _api;

  Stream<Shop> streamShop(String sellerId) => _api.watch(
        {ApiTopics.shops, ApiTopics.products, ApiTopics.kits},
        () async =>
            Shop.fromJson(asJsonMap(await _api.get('/shops/$sellerId'))),
      );

  /// The shop's active products, best sellers first (first 50).
  Stream<List<Product>> streamShopProducts(String sellerId) => _api.watch(
        {ApiTopics.products},
        () async => asJsonList(await _api.get('/products', query: {
          'sellerId': sellerId,
          'sort': 'popularity',
          'perPage': 50,
        }))
            .map(Product.fromJson)
            .toList(),
      );

  Stream<Shop> streamMyShop() => _api.watch(
        {ApiTopics.shops},
        () async => Shop.fromJson(asJsonMap(await _api.get('/seller/shop'))),
      );

  Future<void> updateMyShop(Shop shop) async {
    await _api.put('/seller/shop', shop.toProfileJson());
    _api.notifyChanged(const [ApiTopics.shops]);
  }
}
