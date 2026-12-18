import 'package:pooja_pasal/core/network/json_reader.dart';

class OrderItem {
  final String productId;
  final String name;
  final double price;
  final int qty;
  final String sellerId;
  final String sellerName;
  final String image;

  const OrderItem({
    required this.productId,
    required this.name,
    required this.price,
    required this.qty,
    required this.sellerId,
    this.sellerName = '',
    this.image = '',
  });

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      productId: map.str('productId'),
      name: map.str('name'),
      price: map.dbl('price'),
      qty: map.integer('qty', 1),
      sellerId: map.str('sellerId'),
      sellerName: map.str('sellerName'),
      image: map.str('image'),
    );
  }
}

/// One shop's part of an order's money (`order_shops` in the API). The
/// shop's own [commission] and [earning] are only sent to that shop and
/// admins; buyers get null.
class OrderShopShare {
  final String sellerId;
  final String shopName;
  final double itemsSubtotal;
  final double discount;
  final double deliveryFee;
  final double payable;
  final double? commission;
  final double? earning;

  /// How far this shop has got with its part.
  final String status;
  final bool cashCollected;

  /// Who carries this part (`own_rider`, `pathao`, …) and how to follow it.
  final String? courier;
  final String? trackingCode;
  final String? trackingUrl;
  final String? riderName;
  final String? riderPhone;

  const OrderShopShare({
    required this.sellerId,
    required this.shopName,
    this.itemsSubtotal = 0,
    this.discount = 0,
    this.deliveryFee = 0,
    this.payable = 0,
    this.commission,
    this.earning,
    this.status = 'pending',
    this.cashCollected = false,
    this.courier,
    this.trackingCode,
    this.trackingUrl,
    this.riderName,
    this.riderPhone,
  });

  bool get hasTracking => courier != null && courier!.isNotEmpty;

  /// A bill exists once the shop has confirmed (and stays if cancelled
  /// later, stamped as such by the server).
  bool get billReady => status != 'pending' && status != 'cancelled';

  factory OrderShopShare.fromMap(Map<String, dynamic> map) => OrderShopShare(
        sellerId: map.str('sellerId'),
        shopName: map.str('shopName'),
        itemsSubtotal: map.dbl('itemsSubtotal'),
        discount: map.dbl('discount'),
        deliveryFee: map.dbl('deliveryFee'),
        payable: map.dbl('payable'),
        commission: map['commission'] == null ? null : map.dbl('commission'),
        earning: map['earning'] == null ? null : map.dbl('earning'),
        status: map.str('status', 'pending'),
        cashCollected: map.flag('cashCollected'),
        courier: map.strOrNull('courier'),
        trackingCode: map.strOrNull('trackingCode'),
        trackingUrl: map.strOrNull('trackingUrl'),
        riderName: map.strOrNull('riderName'),
        riderPhone: map.strOrNull('riderPhone'),
      );
}

/// Fulfillment status of the order itself. Kept strictly separate from
/// [paymentStatuses] — an order can be `confirmed` while still
/// `paymentStatus: pending` (e.g. Cash on Delivery), and payment can be
/// `paid` while the order is still `processing`.
const List<String> orderStatuses = [
  'pending',
  'confirmed',
  'processing',
  'shipped',
  'delivered',
  'cancelled',
  'returned',
  'refunded',
];

/// Payment lifecycle, independent of [orderStatuses]. Mirrors
/// `Order::PAYMENT_STATUSES` in the Laravel API — keep both in sync.
const List<String> paymentStatuses = [
  'pending',
  'processing',
  'paid',
  'failed',
  'refunded',
  'partially_refunded',
];

class StatusHistoryEntry {
  final String status;
  final DateTime? timestamp;
  final String changedBy;
  final String note;

  const StatusHistoryEntry({
    required this.status,
    required this.changedBy,
    this.timestamp,
    this.note = '',
  });

  factory StatusHistoryEntry.fromMap(Map<String, dynamic> map) {
    return StatusHistoryEntry(
      status: map.str('status'),
      changedBy: map.str('changedBy'),
      note: map.str('note'),
      timestamp: map.date('timestamp'),
    );
  }
}

class PoojaOrder {
  final String id;
  final String buyerId;
  final List<String> sellerIds;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final double discount;

  /// Reward points used on this order (Rs. 1 each).
  final int pointsUsed;
  final double tax;
  final double totalAmount;
  final String status;
  final String paymentStatus;
  final String paymentMethod;
  final String? paymentRef;
  final String shippingAddress;
  final List<StatusHistoryEntry> statusHistory;
  final DateTime? createdAt;
  final String? couponCode;

  /// Who placed the order and how to reach them (as at checkout).
  final String customerName;
  final String customerPhone;

  /// The buyer's puja date (a calendar day, no time): the shop must
  /// deliver on or before it. Null when the buyer didn't set one.
  final DateTime? neededBy;

  /// The buyer's instructions to the shop ("pack flowers separately").
  final String buyerNote;

  /// Sent to someone else: no prices in the box, and [giftMessage] with it.
  final bool isGift;

  /// Shops and admins only: 'ok', 'watch' or 'high', and how many Cash on
  /// Delivery orders this buyer refused at the door before.
  final String buyerRiskLevel;
  final int buyerRefusedCod;
  final String giftMessage;

  /// `morning`, `afternoon` or `evening`; null when any time suits.
  final String? deliverySlot;

  /// `delivery`, or `pickup` when the buyer collects from the shop.
  final String fulfilment;

  /// Kit bundle discounts (separate from the coupon's [discount]).
  final double bundleDiscount;

  /// The order's money split by shop.
  final List<OrderShopShare> shops;

  final double? _amountDue;

  /// What the buyer owes: less than [totalAmount] when a shop cancelled
  /// its part.
  double get amountDue => _amountDue ?? totalAmount;

  /// Several shops, each delivering on its own.
  bool get isShared => shops.length > 1;

  bool get isPickup => fulfilment == 'pickup';

  const PoojaOrder({
    required this.id,
    required this.buyerId,
    required this.sellerIds,
    required this.items,
    required this.totalAmount,
    required this.status,
    required this.shippingAddress,
    this.subtotal = 0,
    this.deliveryFee = 0,
    this.discount = 0,
    this.pointsUsed = 0,
    this.tax = 0,
    this.paymentStatus = 'pending',
    this.paymentMethod = 'cod',
    this.paymentRef,
    this.statusHistory = const [],
    this.createdAt,
    this.couponCode,
    this.customerName = '',
    this.customerPhone = '',
    this.neededBy,
    this.buyerNote = '',
    this.isGift = false,
    this.buyerRiskLevel = 'ok',
    this.buyerRefusedCod = 0,
    this.giftMessage = '',
    this.deliverySlot,
    this.fulfilment = 'delivery',
    this.bundleDiscount = 0,
    this.shops = const [],
    double? amountDue,
  }) : _amountDue = amountDue;

  /// Not yet delivered, cancelled, returned or refunded.
  bool get isOpen =>
      const {'pending', 'confirmed', 'processing', 'shipped'}.contains(status);

  /// How urgent the puja date makes this order on [today].
  PujaUrgency urgencyOn(DateTime today) =>
      PujaUrgency.of(neededBy, today: today, open: isOpen);

  factory PoojaOrder.fromJson(Map<String, dynamic> map) {
    return PoojaOrder(
      id: map.str('id'),
      buyerId: map.str('buyerId'),
      sellerIds: map.strings('sellerIds'),
      items: map.objects('items').map(OrderItem.fromMap).toList(),
      subtotal: map.dbl('subtotal'),
      deliveryFee: map.dbl('deliveryFee'),
      discount: map.dbl('discount'),
      pointsUsed: map.integer('pointsUsed'),
      tax: map.dbl('tax'),
      totalAmount: map.dbl('totalAmount'),
      status: map.str('status', 'pending'),
      paymentStatus: map.str('paymentStatus', 'pending'),
      paymentMethod: map.str('paymentMethod', 'cod'),
      paymentRef: map.strOrNull('paymentRef'),
      shippingAddress: map.str('shippingAddress'),
      statusHistory:
          map.objects('statusHistory').map(StatusHistoryEntry.fromMap).toList(),
      createdAt: map.date('createdAt'),
      couponCode: map.strOrNull('couponCode'),
      customerName: map.str('customerName'),
      customerPhone: map.str('customerPhone'),
      neededBy: parsePujaDate(map.strOrNull('neededBy')),
      buyerNote: map.str('buyerNote'),
      isGift: map.flag('isGift'),
      buyerRiskLevel: map['buyerRisk'] is Map
          ? ((map['buyerRisk'] as Map)['level'] as String? ?? 'ok')
          : 'ok',
      buyerRefusedCod: map['buyerRisk'] is Map
          ? ((map['buyerRisk'] as Map)['refused'] as num? ?? 0).toInt()
          : 0,
      giftMessage: map.str('giftMessage'),
      deliverySlot: switch (map['deliverySlot']) {
        final String slot when slot.isNotEmpty => slot,
        _ => null,
      },
      fulfilment: map.str('fulfilment', 'delivery'),
      bundleDiscount: map.dbl('bundleDiscount'),
      shops: map.objects('shops').map(OrderShopShare.fromMap).toList(),
      amountDue: map['amountDue'] == null ? null : map.dbl('amountDue'),
    );
  }
}

/// Parses the API's `Y-m-d` puja date as a local calendar day.
DateTime? parsePujaDate(String? value) {
  if (value == null || value.length < 10) return null;
  final parts = value.substring(0, 10).split('-').map(int.tryParse).toList();
  if (parts.length != 3 || parts.any((p) => p == null)) return null;
  return DateTime(parts[0]!, parts[1]!, parts[2]!);
}

/// `Y-m-d` for the API.
String formatPujaDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

/// How close an open order is to its puja date. Mirrors the API's
/// "due soon" window (`shop.due_soon_days`, 2 days).
enum PujaUrgency {
  none,
  later,
  dueSoon,
  today,
  overdue;

  static const dueSoonDays = 2;

  static PujaUrgency of(DateTime? neededBy,
      {required DateTime today, bool open = true}) {
    if (neededBy == null || !open) return PujaUrgency.none;
    final day = DateTime(neededBy.year, neededBy.month, neededBy.day);
    final now = DateTime(today.year, today.month, today.day);
    final days = day.difference(now).inDays;
    if (days < 0) return PujaUrgency.overdue;
    if (days == 0) return PujaUrgency.today;
    if (days <= dueSoonDays) return PujaUrgency.dueSoon;
    return PujaUrgency.later;
  }

  /// Counts toward the seller's "due soon" number.
  bool get needsAttention =>
      this == dueSoon || this == today || this == overdue;
}

/// Result of `POST /orders` — carries the server-computed authoritative
/// total back to the client (e.g. so checkout can show what COD will cost).
class CreateOrderResult {
  final String orderId;
  final double totalAmount;
  final bool deduplicated;

  const CreateOrderResult({
    required this.orderId,
    required this.totalAmount,
    required this.deduplicated,
  });
}

/// Seller work order: open orders with a puja date first (soonest date
/// first), then everything else in its original (newest-first) order.
List<PoojaOrder> urgentFirst(List<PoojaOrder> orders) {
  final dated = [
    for (final o in orders)
      if (o.isOpen && o.neededBy != null) o
  ]..sort((a, b) => a.neededBy!.compareTo(b.neededBy!));
  return [
    ...dated,
    for (final o in orders)
      if (!(o.isOpen && o.neededBy != null)) o
  ];
}
