import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';

/// Pooja kits: `/kits` for buyers, `/seller/kits` for the shop that builds
/// them. Kit prices follow product prices, so kit streams also refresh when
/// products change.
class KitRemoteDataSource {
  KitRemoteDataSource(this._api);

  final ApiClient _api;

  List<PoojaKit> _kits(dynamic payload) =>
      asJsonList(payload).map(PoojaKit.fromJson).toList();

  Stream<List<PoojaKit>> streamKits({String? sellerId, String? festival}) =>
      _api.watch(
        {ApiTopics.kits, ApiTopics.products},
        () async => _kits(await _api
            .get('/kits', query: {'sellerId': sellerId, 'festival': festival})),
      );

  Stream<PoojaKit> streamKit(String kitId) => _api.watch(
        {ApiTopics.kits, ApiTopics.products},
        () async =>
            PoojaKit.fromJson(asJsonMap(await _api.get('/kits/$kitId'))),
      );

  /// Adds the ticked [productIds] (all items when null) to the cart.
  Future<KitCartResult> addToCart(String kitId,
      {Set<String>? productIds}) async {
    final payload = await _api.post('/kits/$kitId/add-to-cart', {
      if (productIds != null) 'productIds': productIds.toList(),
    });
    _api.notifyChanged(const [ApiTopics.cart]);
    return KitCartResult.fromJson(
        payload is Map<String, dynamic> ? payload : const {});
  }

  // ---- Seller ----

  Stream<List<PoojaKit>> streamMyKits() => _api.watch(
        {ApiTopics.kits, ApiTopics.products},
        () async => _kits(await _api.get('/seller/kits')),
      );

  Future<void> save(PoojaKit kit) async {
    if (kit.id.isEmpty) {
      await _api.post('/seller/kits', kit.toJson());
    } else {
      await _api.put('/seller/kits/${kit.id}', kit.toJson());
    }
    _api.notifyChanged(const [ApiTopics.kits]);
  }

  Future<void> setActive(String kitId, bool isActive) async {
    await _api.patch('/seller/kits/$kitId/active', {'isActive': isActive});
    _api.notifyChanged(const [ApiTopics.kits]);
  }

  Future<void> delete(String kitId) async {
    await _api.delete('/seller/kits/$kitId');
    _api.notifyChanged(const [ApiTopics.kits]);
  }
}
