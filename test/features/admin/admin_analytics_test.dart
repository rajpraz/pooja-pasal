import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/features/admin/analytics/admin_analytics.dart';

void main() {
  test('reads the analytics response', () {
    final a = AdminAnalytics.fromJson({
      'kpis': {
        'revenue': {'value': 1200, 'previous': 1000},
        'orders': {'value': 3, 'previous': 0},
      },
      'series': [
        {'start': '2026-12-07', 'revenue': 200, 'orders': 1},
        {'start': 'bad', 'revenue': 1},
      ],
      'topProducts': [
        {
          'productId': 'p1',
          'name': 'Kit',
          'image': '',
          'units': 2,
          'revenue': 3000
        },
      ],
      'categories': [
        {'name': 'Pooja Kits', 'revenue': 3000},
      ],
      'nextFestival': {
        'name': 'Maha Shivaratri',
        'nameNe': 'महाशिवरात्रि',
        'date': '2027-03-06',
        'daysAway': 88,
        'festivalTag': 'Shivaratri',
        'productsOnSale': 2,
        'lastYear': {'revenue': 9000, 'units': 6},
        'stockAlerts': [
          {'productId': 'p2', 'name': 'Lingam', 'stock': 1, 'image': ''},
        ],
      },
      'topShops': [
        {'sellerId': 's1', 'shopName': 'Shree', 'orders': 4, 'revenue': 5000},
      ],
    }, AnalyticsPeriod.month);

    expect(a.revenue.change, closeTo(0.2, 1e-9));
    expect(a.orders.change, isNull, reason: 'nothing to compare with');
    expect(a.averageOrder.value, 0, reason: 'missing KPIs default to 0');
    expect(a.series, hasLength(1));
    expect(a.series.single.start, DateTime(2026, 12, 7));
    expect(a.topProducts.single.units, 2);
    expect(a.categories.single.name, 'Pooja Kits');
    expect(a.topShops.single.orders, 4);
    expect(a.nextFestival?.daysAway, 88);
    expect(a.nextFestival?.lastYearRevenue, 9000);
    expect(a.nextFestival?.stockAlerts.single.stock, 1);
    expect(
        AdminAnalytics.fromJson({}, AnalyticsPeriod.week).nextFestival, isNull);
  });

  test('period codes match the API', () {
    expect(AnalyticsPeriod.values.map((p) => p.code), ['7d', '30d', '12m']);
  });
}
