import 'package:pooja_pasal/core/network/json_reader.dart';

/// How a walk-in customer paid, as the API names it.
const counterPaymentMethods = {
  'cash': 'Cash',
  'qr': 'QR',
  'card': 'Card',
  'other': 'Other',
};

/// One line being rung up. [price] may differ from the listed price.
class CounterLine {
  final String productId;
  final String name;
  final double price;
  final int qty;

  const CounterLine({
    required this.productId,
    required this.name,
    required this.price,
    this.qty = 1,
  });

  double get total => price * qty;

  CounterLine copyWith({double? price, int? qty}) => CounterLine(
      productId: productId,
      name: name,
      price: price ?? this.price,
      qty: qty ?? this.qty);

  factory CounterLine.fromMap(Map<String, dynamic> map) => CounterLine(
        productId: map.str('productId'),
        name: map.str('name'),
        price: map.dbl('price'),
        qty: map.integer('qty', 1),
      );

  Map<String, dynamic> toJson() =>
      {'productId': productId, 'qty': qty, 'price': price};
}

class CounterSale {
  final String id;
  final double total;
  final String paymentMethod;
  final String customerName;
  final bool voided;
  final List<CounterLine> items;
  final DateTime? createdAt;

  const CounterSale({
    required this.id,
    required this.total,
    required this.items,
    this.paymentMethod = 'cash',
    this.customerName = '',
    this.voided = false,
    this.createdAt,
  });

  /// "2 × Diya, 1 × Incense".
  String get itemsLabel => items.map((i) => '${i.qty} × ${i.name}').join(', ');

  factory CounterSale.fromJson(Map<String, dynamic> map) => CounterSale(
        id: map.str('id'),
        total: map.dbl('total'),
        paymentMethod: map.str('paymentMethod', 'cash'),
        customerName: map.str('customerName'),
        voided: map.flag('voided'),
        items: map.objects('items').map(CounterLine.fromMap).toList(),
        createdAt: map.date('createdAt'),
      );
}

/// The counter book: recent sales and the shop's takings.
class CounterBook {
  final List<CounterSale> sales;
  final double today;
  final double month;

  const CounterBook({this.sales = const [], this.today = 0, this.month = 0});

  factory CounterBook.fromJson(Map<String, dynamic> map) {
    final summary = map['summary'];
    final totals =
        summary is Map<String, dynamic> ? summary : const <String, dynamic>{};
    return CounterBook(
      sales: map.objects('data').map(CounterSale.fromJson).toList(),
      today: totals.dbl('counterSalesToday'),
      month: totals.dbl('counterSalesMonth'),
    );
  }
}
