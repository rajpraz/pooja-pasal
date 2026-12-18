import 'package:pooja_pasal/core/network/json_reader.dart';

class Product {
  final String id;
  final String name;
  final String description;
  final double price;
  final String category;
  final List<String> images;
  final int stock;
  final String sellerId;
  final String sellerName;
  final DateTime? createdAt;
  final bool isActive;
  final String festivalTag;

  /// Printed code (EAN/UPC or the seller's own) for scanning at the counter.
  final String barcode;
  final double ratingAverage;
  final int ratingCount;
  final int lowStockThreshold;

  /// Seller/admin lists only: buyers asking to be told when it's back.
  final int restockRequests;

  /// The seller's own price. [price] is what a buyer pays now, which is
  /// lower only while a flash sale runs. Edit forms and saves use this.
  final double regularPrice;

  /// Set only while a flash sale runs.
  final double? salePrice;
  final DateTime? saleEndsAt;

  const Product({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.category,
    required this.images,
    required this.stock,
    required this.sellerId,
    this.sellerName = '',
    required this.isActive,
    this.createdAt,
    this.festivalTag = '',
    this.barcode = '',
    this.ratingAverage = 0,
    this.ratingCount = 0,
    this.lowStockThreshold = 5,
    this.restockRequests = 0,
    double? regularPrice,
    this.salePrice,
    this.saleEndsAt,
  }) : regularPrice = regularPrice ?? price;

  bool get onSale => salePrice != null;

  /// Percent off during a sale, rounded (0 when there is none).
  int get salePercentOff => !onSale || regularPrice <= 0
      ? 0
      : ((1 - price / regularPrice) * 100).round();

  /// Same threshold check as the API's low-stock notification
  /// (`NotificationService::stockChanged`), so the seller-facing badge
  /// agrees with when the alert is sent.
  bool get isLowStock => stock > 0 && stock <= lowStockThreshold;
  bool get isOutOfStock => stock <= 0;

  String get image => images.isNotEmpty ? images.first : '';

  factory Product.fromJson(Map<String, dynamic> map) {
    return Product(
      id: map.str('id'),
      name: map.str('name'),
      description: map.str('description'),
      price: map.dbl('price'),
      category: map.str('category'),
      images: map.strings('images'),
      stock: map.integer('stock'),
      sellerId: map.str('sellerId'),
      // The seller's approved shop name (or their name), from the API.
      sellerName: map.str('sellerName'),
      isActive: map.flag('isActive', true),
      createdAt: map.date('createdAt'),
      festivalTag: map.str('festivalTag'),
      barcode: map.str('barcode'),
      // Maintained by the API as reviews come in.
      ratingAverage: map.dbl('ratingAverage'),
      ratingCount: map.integer('ratingCount'),
      lowStockThreshold: map.integer('lowStockThreshold', 5),
      restockRequests: map.integer('restockRequests'),
      regularPrice:
          map['regularPrice'] == null ? null : map.dbl('regularPrice'),
      salePrice: map['salePrice'] == null ? null : map.dbl('salePrice'),
      saleEndsAt: map.date('saleEndsAt'),
    );
  }

  /// Body for `POST/PUT /seller/products`. Seller and ratings are set by
  /// the server, never sent.
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'description': description,
      // Never the sale price: a save mid-sale must keep the regular one.
      'price': regularPrice,
      'category': category,
      'images': images,
      'stock': stock,
      'isActive': isActive,
      'festivalTag': festivalTag,
      'barcode': barcode,
      'lowStockThreshold': lowStockThreshold,
    };
  }

  /// Widget-friendly map shape used by the existing ProductCard/DetailPage widgets.
  Map<String, dynamic> toDisplayMap() {
    return {
      'id': id,
      'image': image,
      'images': images,
      'name': name,
      'price': price,
      'oldPrice': onSale ? regularPrice : null,
      'description': description,
      'category': category,
      'stock': stock,
      'sellerId': sellerId,
      'festivalTag': festivalTag,
    };
  }
}
