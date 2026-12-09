import 'package:pooja_pasal/features/cart/domain/entities/cart_line_validation.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';

/// The cart lines of one shop, with that shop's server-priced terms.
class CartShopGroup {
  /// Null for lines the server hasn't priced yet, or without a shop.
  final QuoteShop? shop;
  final List<CartLineValidation> lines;

  const CartShopGroup(this.shop, this.lines);

  /// What is still missing for free delivery, or null when this shop has no
  /// free-delivery offer or it's already earned.
  double? get awayFromFreeDelivery {
    final s = shop;
    if (s == null || s.deliveryFee <= 0 || s.freeDeliveryThreshold <= 0) {
      return null;
    }
    final missing = s.freeDeliveryThreshold - s.itemsSubtotal;
    return missing > 0 ? missing : null;
  }

  bool get freeDeliveryEarned {
    final s = shop;
    return s != null && s.freeDeliveryThreshold > 0 && s.deliveryFee == 0;
  }

  /// 0..1 progress toward free delivery.
  double get progress {
    final s = shop;
    if (s == null || s.freeDeliveryThreshold <= 0) return 0;
    return (s.itemsSubtotal / s.freeDeliveryThreshold).clamp(0, 1).toDouble();
  }
}

/// Splits the cart by shop, in the order shops first appear. Each shop
/// delivers and charges on its own, so the cart shows them separately.
List<CartShopGroup> groupCartByShop(
    List<CartLineValidation> lines, List<QuoteShop> shops) {
  final order = <String>[];
  final byShop = <String, List<CartLineValidation>>{};
  for (final line in lines) {
    final key = line.item.sellerId;
    if (!byShop.containsKey(key)) order.add(key);
    byShop.putIfAbsent(key, () => []).add(line);
  }
  return [
    for (final key in order)
      CartShopGroup(
          shops.where((s) => s.sellerId == key && key.isNotEmpty).firstOrNull,
          byShop[key]!),
  ];
}
