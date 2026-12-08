import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';

PoojaOrder _order(String id, {String status = 'pending', String? neededBy}) =>
    PoojaOrder.fromJson({
      'id': id,
      'status': status,
      'items': const <Object>[],
      'totalAmount': 100,
      'shippingAddress': 'x',
      'neededBy': neededBy,
    });

void main() {
  // Afternoon on purpose: the time of day must not change the result.
  final today = DateTime(2026, 12, 8, 15, 30);

  group('puja date parsing', () {
    test('reads the API date as a local calendar day', () {
      expect(parsePujaDate('2026-12-10'), DateTime(2026, 12, 10));
      expect(parsePujaDate(null), isNull);
      expect(parsePujaDate('garbage'), isNull);
      expect(formatPujaDate(DateTime(2027, 1, 5, 23, 59)), '2027-01-05');
    });

    test('order carries date and note', () {
      final order = PoojaOrder.fromJson({
        'id': 'o1',
        'neededBy': '2026-12-10',
        'buyerNote': 'Pack flowers separately',
      });
      expect(order.neededBy, DateTime(2026, 12, 10));
      expect(order.buyerNote, 'Pack flowers separately');
      expect(PoojaOrder.fromJson({'id': 'o2'}).neededBy, isNull);
    });
  });

  group('urgency', () {
    PujaUrgency u(String? date, {String status = 'pending'}) =>
        _order('o', status: status, neededBy: date).urgencyOn(today);

    test('by days left, matching the API due-soon window', () {
      expect(u(null), PujaUrgency.none);
      expect(u('2026-12-07'), PujaUrgency.overdue);
      expect(u('2026-12-08'), PujaUrgency.today);
      expect(u('2026-12-10'), PujaUrgency.dueSoon);
      expect(u('2026-12-11'), PujaUrgency.later);
    });

    test('finished orders are never urgent', () {
      expect(u('2026-12-07', status: 'delivered'), PujaUrgency.none);
      expect(u('2026-12-08', status: 'cancelled'), PujaUrgency.none);
      expect(u('2026-12-08', status: 'shipped'), PujaUrgency.today);
    });
  });

  test('urgentFirst puts open dated orders first, soonest first', () {
    final orders = [
      _order('newest-undated'),
      _order('later', neededBy: '2026-12-20'),
      _order('delivered-soon', status: 'delivered', neededBy: '2026-12-08'),
      _order('soon', neededBy: '2026-12-09'),
    ];
    expect(urgentFirst(orders).map((o) => o.id),
        ['soon', 'later', 'newest-undated', 'delivered-soon']);
  });
}
