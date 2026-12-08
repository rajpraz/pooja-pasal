import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';

/// A festival collection (Dashain, Tihar, …), managed by admins.
class Festival {
  final String id;
  final String name;
  final String tagline;

  /// `#RRGGBB`, or empty to use a theme colour.
  final String color;
  final String imageUrl;
  final int sortOrder;
  final bool isActive;
  final int productCount;

  const Festival({
    required this.id,
    required this.name,
    this.tagline = '',
    this.color = '',
    this.imageUrl = '',
    this.sortOrder = 0,
    this.isActive = true,
    this.productCount = 0,
  });

  factory Festival.fromJson(Map<String, dynamic> map) => Festival(
        id: map.str('id'),
        name: map.str('name'),
        tagline: map.str('tagline'),
        color: map.str('color'),
        imageUrl: map.str('imageUrl'),
        sortOrder: map.integer('sortOrder'),
        isActive: map.flag('isActive', true),
        productCount: map.integer('productCount'),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'tagline': tagline,
        'color': color,
        'imageUrl': imageUrl,
        'sortOrder': sortOrder,
        'isActive': isActive,
      };

  /// Theme colours used, in turn, for festivals without their own colour.
  static List<Color> get _fallbacks => [
        AppColors.saffron,
        AppColors.brand,
        AppColors.festivalSlate,
        AppColors.festivalRose,
      ];

  /// The admin's colour, else a theme colour picked from the name so the
  /// same festival always gets the same one.
  Color get displayColor {
    final parsed = parseHexColor(color);
    if (parsed != null) return parsed;
    final palette = _fallbacks;
    return palette[
        name.codeUnits.fold<int>(0, (a, b) => a + b) % palette.length];
  }
}

/// `#RRGGBB` → [Color], or null when it isn't one.
Color? parseHexColor(String hex) {
  final match = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex.trim());
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}
