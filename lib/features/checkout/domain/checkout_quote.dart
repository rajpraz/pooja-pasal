import 'package:pooja_pasal/core/network/json_reader.dart';

/// One shop's part of a quote: its own delivery fee and pickup terms.
class QuoteShop {
  final String sellerId;
  final String shopName;
  final double itemsSubtotal;
  final double discount;
  final double deliveryFee;
  final double freeDeliveryThreshold;
  final bool offersPickup;
  final String pickupAddress;

  /// False when this shop doesn't deliver to the chosen city.
  final bool deliversHere;

  const QuoteShop({
    required this.sellerId,
    required this.shopName,
    this.itemsSubtotal = 0,
    this.discount = 0,
    this.deliveryFee = 0,
    this.freeDeliveryThreshold = 0,
    this.offersPickup = false,
    this.pickupAddress = '',
    this.deliversHere = true,
  });

  factory QuoteShop.fromMap(Map<String, dynamic> map) => QuoteShop(
        sellerId: map.str('sellerId'),
        shopName: map.str('shopName'),
        itemsSubtotal: map.dbl('itemsSubtotal'),
        discount: map.dbl('discount'),
        deliveryFee: map.dbl('deliveryFee'),
        freeDeliveryThreshold: map.dbl('freeDeliveryThreshold'),
        offersPickup: map.flag('offersPickup'),
        pickupAddress: map.str('pickupAddress'),
        deliversHere: map.flag('deliversHere', true),
      );

  /// "Shop (Gaushala, Kathmandu)" for pickup instructions.
  String get pickupLabel =>
      pickupAddress.isEmpty ? shopName : '$shopName ($pickupAddress)';
}

/// A kit bundle discount the order earned.
class QuoteBundle {
  final String kitName;
  final double discount;

  const QuoteBundle({required this.kitName, required this.discount});
}

/// What the API will charge (`POST /checkout/quote`, or the cart's
/// `summary`): the same `PricingService` the order is placed with, so the
/// preview always matches the real total.
class CheckoutQuote {
  final double subtotal;
  final String? couponCode;
  final double couponDiscount;
  final double bundleDiscount;
  final double deliveryFee;
  final double tax;
  final double total;
  final String fulfilment;
  final bool pickupAvailable;

  /// Some shop only delivers to certain cities and none is chosen yet.
  final bool needsCity;
  final List<QuoteShop> shops;
  final List<QuoteBundle> bundles;

  /// Reward points applied (1 point = Rs. 1), the buyer's balance, and the
  /// most this order can take.
  final int pointsUsed;
  final int pointsBalance;
  final int pointsMax;

  const CheckoutQuote({
    required this.subtotal,
    required this.total,
    this.couponCode,
    this.couponDiscount = 0,
    this.bundleDiscount = 0,
    this.deliveryFee = 0,
    this.tax = 0,
    this.fulfilment = 'delivery',
    this.pickupAvailable = false,
    this.needsCity = false,
    this.shops = const [],
    this.bundles = const [],
    this.pointsUsed = 0,
    this.pointsBalance = 0,
    this.pointsMax = 0,
  });

  /// From a quote (`couponDiscount`, `bundleDiscount`) or the cart summary
  /// (`discount` is the kit discount there; no coupon yet).
  factory CheckoutQuote.fromJson(Map<String, dynamic> map) => CheckoutQuote(
        subtotal: map.dbl('subtotal'),
        couponCode: map.strOrNull('couponCode'),
        couponDiscount: map.dbl('couponDiscount'),
        bundleDiscount: map.containsKey('bundleDiscount')
            ? map.dbl('bundleDiscount')
            : map.dbl('discount'),
        deliveryFee: map.dbl('deliveryFee'),
        tax: map.dbl('tax'),
        total: map.dbl('total'),
        fulfilment: map.str('fulfilment', 'delivery'),
        pickupAvailable: map.flag('pickupAvailable'),
        needsCity: map.flag('needsCity'),
        shops: map.objects('shops').map(QuoteShop.fromMap).toList(),
        bundles: map
            .objects('bundles')
            .map((b) => QuoteBundle(
                kitName: b.str('kitName'), discount: b.dbl('discount')))
            .toList(),
        pointsUsed: map.integer('pointsUsed'),
        pointsBalance: map.integer('pointsBalance'),
        pointsMax: map.integer('pointsMax'),
      );
}
