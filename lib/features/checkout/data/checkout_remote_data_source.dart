import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';

/// Prices a checkout without placing it. An interface so checkout can be
/// tested without HTTP.
abstract class CheckoutPricing {
  /// Throws the API's error, e.g. a coupon that doesn't apply, or pickup
  /// that one of the shops doesn't offer.
  Future<CheckoutQuote> quote({
    required List<CartItem> items,
    String? couponCode,
    String fulfilment = 'delivery',
    String? city,
    int usePoints = 0,
  });
}

class CheckoutRemoteDataSource implements CheckoutPricing {
  CheckoutRemoteDataSource(this._api);

  final ApiClient _api;

  @override
  Future<CheckoutQuote> quote({
    required List<CartItem> items,
    String? couponCode,
    String fulfilment = 'delivery',
    String? city,
    int usePoints = 0,
  }) async {
    final payload = await _api.post('/checkout/quote', {
      'items':
          items.map((e) => {'productId': e.productId, 'qty': e.qty}).toList(),
      if (couponCode != null && couponCode.isNotEmpty) 'couponCode': couponCode,
      'fulfilment': fulfilment,
      if (city != null && city.isNotEmpty) 'city': city,
      if (usePoints > 0) 'usePoints': usePoints,
    });
    return CheckoutQuote.fromJson(asJsonMap(payload));
  }

  /// The cities a shop can deliver to, from the server.
  Future<List<String>> cities() async {
    final payload = await _api.get('/cities');
    final data = payload is Map<String, dynamic> ? payload['data'] : null;
    return data is List ? data.map((e) => '$e').toList() : const [];
  }

  /// The cart's server-priced summary (each shop's delivery, kit discounts).
  Stream<CheckoutQuote> streamCartSummary() => _api.watch(
        {ApiTopics.cart, ApiTopics.products},
        () async {
          final payload = await _api.get('/cart');
          final summary =
              payload is Map<String, dynamic> ? payload['summary'] : null;
          return CheckoutQuote.fromJson(
              summary is Map<String, dynamic> ? summary : const {});
        },
      );
}
