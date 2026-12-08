import 'package:pooja_pasal/core/network/json_reader.dart';

/// A seller's public storefront (`ShopResource` in the API).
class Shop {
  final String id;
  final String shopName;
  final String tagline;
  final String about;
  final String city;
  final String address;
  final String contactPhone;
  final String openingHours;
  final String logo;
  final DateTime? memberSince;
  final int productCount;
  final int kitCount;
  final double ratingAverage;
  final int ratingCount;
  final int deliveredOrders;

  /// What one delivery from this shop costs, and the order size above
  /// which it is free (0 = never free).
  final double deliveryFee;
  final double freeDeliveryThreshold;

  /// True while the shop hasn't set its own fee (the platform's applies).
  final bool usesDefaultDelivery;

  /// Buyers may collect their order from the shop for free.
  final bool offersPickup;

  /// Cities the shop delivers to; empty means anywhere.
  final List<String> deliveryAreas;

  /// Printed on the shop's bills.
  final String panNumber;

  const Shop({
    required this.id,
    required this.shopName,
    this.tagline = '',
    this.about = '',
    this.city = '',
    this.address = '',
    this.contactPhone = '',
    this.openingHours = '',
    this.logo = '',
    this.memberSince,
    this.productCount = 0,
    this.kitCount = 0,
    this.ratingAverage = 0,
    this.ratingCount = 0,
    this.deliveredOrders = 0,
    this.deliveryFee = 0,
    this.freeDeliveryThreshold = 0,
    this.usesDefaultDelivery = true,
    this.offersPickup = false,
    this.deliveryAreas = const [],
    this.panNumber = '',
  });

  /// "Gaushala, Kathmandu" — address and city without repeating the city.
  String get location {
    if (address.isEmpty) return city;
    if (city.isEmpty || address.toLowerCase().contains(city.toLowerCase())) {
      return address;
    }
    return '$address, $city';
  }

  factory Shop.fromJson(Map<String, dynamic> map) => Shop(
        id: map.str('id'),
        shopName: map.str('shopName'),
        tagline: map.str('tagline'),
        about: map.str('about'),
        city: map.str('city'),
        address: map.str('address'),
        contactPhone: map.str('contactPhone'),
        openingHours: map.str('openingHours'),
        logo: map.str('logo'),
        memberSince: map.date('memberSince'),
        productCount: map.integer('productCount'),
        kitCount: map.integer('kitCount'),
        ratingAverage: map.dbl('ratingAverage'),
        ratingCount: map.integer('ratingCount'),
        deliveredOrders: map.integer('deliveredOrders'),
        deliveryFee: map.dbl('deliveryFee'),
        freeDeliveryThreshold: map.dbl('freeDeliveryThreshold'),
        usesDefaultDelivery: map.flag('usesDefaultDelivery', true),
        offersPickup: map.flag('offersPickup'),
        deliveryAreas: map.strings('deliveryAreas'),
        panNumber: map.str('panNumber'),
      );

  /// Body for `PUT /seller/shop` (the shop name is admin-approved, so it
  /// isn't editable here).
  Map<String, dynamic> toProfileJson() => {
        'tagline': tagline,
        'about': about,
        'city': city,
        'address': address,
        'contactPhone': contactPhone,
        'openingHours': openingHours,
        'logo': logo.isEmpty ? null : logo,
        // Null puts the shop back on the platform's default fee.
        'deliveryFee': usesDefaultDelivery ? null : deliveryFee,
        'freeDeliveryThreshold':
            usesDefaultDelivery ? null : freeDeliveryThreshold,
        'offersPickup': offersPickup,
        'deliveryAreas': deliveryAreas,
        'panNumber': panNumber,
      };
}
