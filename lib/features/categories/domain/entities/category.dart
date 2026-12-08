import 'package:pooja_pasal/core/network/json_reader.dart';

class Category {
  final String id;
  final String name;
  final String imageUrl;
  final bool isActive;
  final int sortOrder;

  /// Products on sale in this category. Only the category list endpoint
  /// sends it; null elsewhere.
  final int? productCount;

  const Category({
    required this.id,
    required this.name,
    this.imageUrl = '',
    this.isActive = true,
    this.sortOrder = 0,
    this.productCount,
  });

  factory Category.fromJson(Map<String, dynamic> map) {
    return Category(
      id: map.str('id'),
      name: map.str('name'),
      imageUrl: map.str('imageUrl'),
      isActive: map.flag('isActive', true),
      sortOrder: map.integer('sortOrder'),
      productCount: map['productCount'] is num
          ? (map['productCount'] as num).toInt()
          : null,
    );
  }
}
