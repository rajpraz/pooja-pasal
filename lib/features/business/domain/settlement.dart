import 'package:pooja_pasal/core/network/json_reader.dart';

/// How money can move between the platform and a shop.
const payoutMethods = {
  'bank': 'Bank',
  'esewa': 'eSewa',
  'khalti': 'Khalti',
  'cash': 'Cash',
  'other': 'Other',
};

/// Money owed either way. A positive [balance] means the platform owes the
/// shop; negative means the shop owes the platform (usually commission on
/// cash-on-delivery orders it collected itself).
class SettlementSummary {
  final double commissionRate;
  final int settledOrders;
  final double grossSales;
  final double sellerDiscounts;
  final double commission;
  final double deliveryFees;
  final double earnings;
  final double collectedBySeller;
  final double paidToSeller;
  final double receivedFromSeller;
  final double balance;
  final double pendingEarnings;

  const SettlementSummary({
    this.commissionRate = 0,
    this.settledOrders = 0,
    this.grossSales = 0,
    this.sellerDiscounts = 0,
    this.commission = 0,
    this.deliveryFees = 0,
    this.earnings = 0,
    this.collectedBySeller = 0,
    this.paidToSeller = 0,
    this.receivedFromSeller = 0,
    this.balance = 0,
    this.pendingEarnings = 0,
  });

  factory SettlementSummary.fromMap(Map<String, dynamic> map) =>
      SettlementSummary(
        commissionRate: map.dbl('commissionRate'),
        settledOrders: map.integer('settledOrders'),
        grossSales: map.dbl('grossSales'),
        sellerDiscounts: map.dbl('sellerDiscounts'),
        commission: map.dbl('commission'),
        deliveryFees: map.dbl('deliveryFees'),
        earnings: map.dbl('earnings'),
        collectedBySeller: map.dbl('collectedBySeller'),
        paidToSeller: map.dbl('paidToSeller'),
        receivedFromSeller: map.dbl('receivedFromSeller'),
        balance: map.dbl('balance'),
        pendingEarnings: map.dbl('pendingEarnings'),
      );
}

/// One delivered order's effect on the balance.
class SettlementEntry {
  final String orderId;
  final DateTime? settledAt;
  final double earning;
  final double commission;
  final double balanceChange;
  final bool collectedBySeller;

  const SettlementEntry({
    required this.orderId,
    this.settledAt,
    this.earning = 0,
    this.commission = 0,
    this.balanceChange = 0,
    this.collectedBySeller = false,
  });

  factory SettlementEntry.fromMap(Map<String, dynamic> map) => SettlementEntry(
        orderId: map.str('orderId'),
        settledAt: map.date('settledAt'),
        earning: map.dbl('earning'),
        commission: map.dbl('commission'),
        balanceChange: map.dbl('balanceChange'),
        collectedBySeller: map.str('collectedBy') == 'seller',
      );
}

class Payout {
  final String id;

  /// Positive: paid to the shop. Negative: received from the shop.
  final double amount;
  final String method;
  final String reference;
  final DateTime? createdAt;

  const Payout({
    required this.id,
    required this.amount,
    this.method = 'bank',
    this.reference = '',
    this.createdAt,
  });

  bool get toSeller => amount >= 0;

  factory Payout.fromMap(Map<String, dynamic> map) => Payout(
        id: map.str('id'),
        amount: map.dbl('amount'),
        method: map.str('method'),
        reference: map.str('reference'),
        createdAt: map.date('createdAt'),
      );
}

/// A shop's full statement.
class SettlementStatement {
  final String sellerId;
  final String shopName;
  final SettlementSummary summary;
  final List<SettlementEntry> entries;
  final List<Payout> payouts;

  const SettlementStatement({
    required this.sellerId,
    required this.shopName,
    this.summary = const SettlementSummary(),
    this.entries = const [],
    this.payouts = const [],
  });

  factory SettlementStatement.fromJson(Map<String, dynamic> map) {
    final summary = map['summary'];
    return SettlementStatement(
      sellerId: map.str('sellerId'),
      shopName: map.str('shopName'),
      summary: SettlementSummary.fromMap(
          summary is Map<String, dynamic> ? summary : const {}),
      entries: map.objects('entries').map(SettlementEntry.fromMap).toList(),
      payouts: map.objects('payouts').map(Payout.fromMap).toList(),
    );
  }
}

/// One row of the admin's list of shops.
class ShopBalance {
  final String sellerId;
  final String shopName;
  final SettlementSummary summary;

  const ShopBalance(
      {required this.sellerId, required this.shopName, required this.summary});

  factory ShopBalance.fromJson(Map<String, dynamic> map) => ShopBalance(
        sellerId: map.str('sellerId'),
        shopName: map.str('shopName'),
        summary: SettlementSummary.fromMap(map),
      );
}
