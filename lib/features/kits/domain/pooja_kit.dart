import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';

/// One line of a kit: a product, how many the ritual needs, and why.
class PoojaKitItem {
  final String productId;
  final String name;
  final String image;
  final double price;
  final int qty;
  final String note;
  final int stock;
  final bool isAvailable;

  const PoojaKitItem({
    required this.productId,
    required this.name,
    required this.price,
    required this.qty,
    this.image = '',
    this.note = '',
    this.stock = 0,
    this.isAvailable = true,
  });

  double get lineTotal => price * qty;

  factory PoojaKitItem.fromMap(Map<String, dynamic> map) => PoojaKitItem(
        productId: map.str('productId'),
        name: map.str('name'),
        image: map.str('image'),
        price: map.dbl('price'),
        qty: map.integer('qty', 1),
        note: map.str('note'),
        stock: map.integer('stock'),
        isAvailable: map.flag('isAvailable', true),
      );

  /// Body line for `POST/PUT /seller/kits`.
  Map<String, dynamic> toJson() =>
      {'productId': productId, 'qty': qty, 'note': note};
}

/// A shop's samagri checklist for one ritual (`PoojaKitResource` in the
/// API). It has no price of its own: each product is charged at its live
/// price when added to the cart.
class PoojaKit {
  final String id;
  final String name;
  final String ritual;
  final String description;
  final String festivalTag;
  final String image;
  final String sellerId;
  final String sellerName;
  final bool isActive;
  final List<PoojaKitItem> items;

  /// Bundle discount the shop gives when enough of the kit is taken.
  final int discountPercent;

  /// Items to take for it right now (0 when there is no discount).
  final int discountMinItems;

  /// The seller's own minimum (0 = every available item).
  final int minItemsForDiscount;

  const PoojaKit({
    required this.id,
    required this.name,
    required this.items,
    this.ritual = '',
    this.description = '',
    this.festivalTag = '',
    this.image = '',
    this.sellerId = '',
    this.sellerName = '',
    this.isActive = true,
    this.discountPercent = 0,
    this.discountMinItems = 0,
    this.minItemsForDiscount = 0,
  });

  bool get hasDiscount => discountPercent > 0 && discountMinItems > 0;

  /// Whether ticking [count] items earns the bundle discount.
  bool earnsDiscount(int count) => hasDiscount && count >= discountMinItems;

  /// [gross] after the bundle discount, if [count] items earn it.
  double discountedPrice(double gross, int count) => earnsDiscount(count)
      ? gross - (gross * discountPercent / 100 * 100).round() / 100
      : gross;

  List<PoojaKitItem> get availableItems =>
      items.where((i) => i.isAvailable).toList();

  /// What adding every available item costs today.
  double get availablePrice =>
      availableItems.fold(0, (sum, i) => sum + i.lineTotal);

  /// Cost of the ticked items, skipping any that can't be bought.
  double priceOf(Set<String> productIds) => items
      .where((i) => i.isAvailable && productIds.contains(i.productId))
      .fold(0, (sum, i) => sum + i.lineTotal);

  /// The first image to show: the kit's own, else its first item's.
  String get coverImage => image.isNotEmpty
      ? image
      : items
          .map((i) => i.image)
          .firstWhere((url) => url.isNotEmpty, orElse: () => '');

  factory PoojaKit.fromJson(Map<String, dynamic> map) => PoojaKit(
        id: map.str('id'),
        name: map.str('name'),
        ritual: map.str('ritual'),
        description: map.str('description'),
        festivalTag: map.str('festivalTag'),
        image: map.str('image'),
        sellerId: map.str('sellerId'),
        sellerName: map.str('sellerName'),
        isActive: map.flag('isActive', true),
        discountPercent: map.integer('discountPercent'),
        discountMinItems: map.integer('discountMinItems'),
        minItemsForDiscount: map.integer('minItemsForDiscount'),
        items: map.objects('items').map(PoojaKitItem.fromMap).toList(),
      );

  /// Body for `POST/PUT /seller/kits`.
  Map<String, dynamic> toJson() => {
        'name': name,
        'ritual': ritual,
        'description': description,
        'festivalTag': festivalTag,
        'image': image.isEmpty ? null : image,
        'isActive': isActive,
        'discountPercent': discountPercent,
        'minItemsForDiscount': minItemsForDiscount,
        'items': items.map((i) => i.toJson()).toList(),
      };
}

/// Reply of `POST /kits/{id}/add-to-cart`.
class KitCartResult {
  final int addedCount;

  /// Names of items skipped because they're sold out or off sale.
  final List<String> skipped;

  /// Names of items added with less than the kit's quantity (low stock).
  final List<String> limited;

  const KitCartResult(
      {required this.addedCount,
      this.skipped = const [],
      this.limited = const []});

  factory KitCartResult.fromJson(Map<String, dynamic> map) {
    final added = map.objects('added');
    return KitCartResult(
      addedCount: added.length,
      skipped: map.objects('skipped').map((m) => m.str('name')).toList(),
      limited: added
          .where((m) => m.flag('limitedByStock'))
          .map((m) => m.str('name'))
          .toList(),
    );
  }

  /// One line for a snackbar.
  String get summary {
    final parts = [
      tr('Added {0} item{1} to cart', [addedCount, addedCount == 1 ? '' : 's'])
    ];
    if (skipped.isNotEmpty) {
      parts.add(tr('{0} out of stock', [skipped.join(', ')]));
    }
    if (limited.isNotEmpty) {
      parts.add(tr('only limited stock of {0}', [limited.join(', ')]));
    }
    return parts.join(' · ');
  }
}
