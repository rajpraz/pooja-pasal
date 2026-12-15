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
  });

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
    );
  }

  /// Body for `POST/PUT /seller/products`. Seller and ratings are set by
  /// the server, never sent.
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'description': description,
      'price': price,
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
      'oldPrice': null,
      'description': description,
      'category': category,
      'stock': stock,
      'sellerId': sellerId,
      'festivalTag': festivalTag,
    };
  }
}
