import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/products/domain/entities/product.dart';
import 'package:pooja_pasal/features/shops/data/shop_remote_data_source.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';

final shopDataSourceProvider = Provider<ShopRemoteDataSource>(
    (ref) => ShopRemoteDataSource(ref.watch(apiClientProvider)));

final shopProvider = StreamProvider.autoDispose.family<Shop, String>(
    (ref, sellerId) => ref.watch(shopDataSourceProvider).streamShop(sellerId));

final shopProductsProvider = StreamProvider.autoDispose
    .family<List<Product>, String>((ref, sellerId) =>
        ref.watch(shopDataSourceProvider).streamShopProducts(sellerId));

final myShopProvider = StreamProvider.autoDispose<Shop>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(shopDataSourceProvider).streamMyShop();
});
