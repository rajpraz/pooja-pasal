import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';

/// The window the admin analytics cover.
enum AnalyticsPeriod {
  week('7d'),
  month('30d'),
  year('12m');

  const AnalyticsPeriod(this.code);

  final String code;
}

/// A number for the period and the same number for the period before.
class Kpi {
  final double value;
  final double previous;

  const Kpi(this.value, this.previous);

  /// Change against the previous period as a fraction (0.18 = +18%), or
  /// null when there was nothing before to compare with.
  double? get change => previous == 0 ? null : (value - previous) / previous;

  static Kpi fromJson(Object? json) {
    final map = json is Map ? json : const <String, dynamic>{};
    double n(Object? v) => (v as num?)?.toDouble() ?? 0;
    return Kpi(n(map['value']), n(map['previous']));
  }
}

class SalesPoint {
  final DateTime start;
  final double revenue;
  final int orders;

  const SalesPoint(this.start, this.revenue, this.orders);
}

class TopProduct {
  final String productId;
  final String name;
  final String image;
  final int units;
  final double revenue;

  const TopProduct(
      this.productId, this.name, this.image, this.units, this.revenue);
}

class CategorySales {
  final String name;
  final double revenue;

  const CategorySales(this.name, this.revenue);
}

class TopShop {
  final String sellerId;
  final String shopName;
  final int orders;
  final double revenue;

  const TopShop(this.sellerId, this.shopName, this.orders, this.revenue);
}

class StockAlert {
  final String productId;
  final String name;
  final int stock;
  final String image;

  const StockAlert(this.productId, this.name, this.stock, this.image);
}

/// The next festival on the calendar and how ready the shop is for it.
class NextFestival {
  final String name;
  final String nameNe;
  final DateTime date;
  final int daysAway;
  final String festivalTag;
  final int productsOnSale;
  final double lastYearRevenue;
  final int lastYearUnits;
  final List<StockAlert> stockAlerts;

  const NextFestival({
    required this.name,
    required this.nameNe,
    required this.date,
    required this.daysAway,
    this.festivalTag = '',
    this.productsOnSale = 0,
    this.lastYearRevenue = 0,
    this.lastYearUnits = 0,
    this.stockAlerts = const [],
  });

  static NextFestival? fromJson(Object? json) {
    if (json is! Map) return null;
    final date = DateTime.tryParse('${json['date']}');
    if (date == null) return null;
    final lastYear = json['lastYear'] is Map
        ? json['lastYear'] as Map<dynamic, dynamic>
        : const <String, dynamic>{};
    return NextFestival(
      name: '${json['name'] ?? ''}',
      nameNe: '${json['nameNe'] ?? ''}',
      date: date,
      daysAway: (json['daysAway'] as num?)?.toInt() ?? 0,
      festivalTag: '${json['festivalTag'] ?? ''}',
      productsOnSale: (json['productsOnSale'] as num?)?.toInt() ?? 0,
      lastYearRevenue: (lastYear['revenue'] as num?)?.toDouble() ?? 0,
      lastYearUnits: (lastYear['units'] as num?)?.toInt() ?? 0,
      stockAlerts: [
        for (final a in (json['stockAlerts'] as List?) ?? const <Object?>[])
          if (a is Map)
            StockAlert('${a['productId'] ?? ''}', '${a['name'] ?? ''}',
                (a['stock'] as num?)?.toInt() ?? 0, '${a['image'] ?? ''}'),
      ],
    );
  }
}

/// `GET /admin/analytics`: sales for a period compared with the one before.
class AdminAnalytics {
  final AnalyticsPeriod period;
  final Kpi revenue;
  final Kpi orders;
  final Kpi averageOrder;
  final Kpi newBuyers;
  final List<SalesPoint> series;
  final List<TopProduct> topProducts;
  final List<CategorySales> categories;
  final List<TopShop> topShops;
  final NextFestival? nextFestival;

  const AdminAnalytics({
    required this.period,
    required this.revenue,
    required this.orders,
    required this.averageOrder,
    required this.newBuyers,
    this.series = const [],
    this.topProducts = const [],
    this.categories = const [],
    this.topShops = const [],
    this.nextFestival,
  });

  factory AdminAnalytics.fromJson(
      Map<String, dynamic> data, AnalyticsPeriod period) {
    final kpis = data['kpis'] is Map
        ? data['kpis'] as Map<dynamic, dynamic>
        : const <String, dynamic>{};
    List<Map<dynamic, dynamic>> list(String key) => [
          for (final e in (data[key] as List?) ?? const <Object?>[])
            if (e is Map) e
        ];
    double n(Object? v) => (v as num?)?.toDouble() ?? 0;
    int i(Object? v) => (v as num?)?.toInt() ?? 0;
    return AdminAnalytics(
      period: period,
      revenue: Kpi.fromJson(kpis['revenue']),
      orders: Kpi.fromJson(kpis['orders']),
      averageOrder: Kpi.fromJson(kpis['averageOrder']),
      newBuyers: Kpi.fromJson(kpis['newBuyers']),
      series: [
        for (final p in list('series'))
          if (DateTime.tryParse('${p['start']}') case final start?)
            SalesPoint(start, n(p['revenue']), i(p['orders'])),
      ],
      topProducts: [
        for (final p in list('topProducts'))
          TopProduct('${p['productId'] ?? ''}', '${p['name'] ?? ''}',
              '${p['image'] ?? ''}', i(p['units']), n(p['revenue'])),
      ],
      categories: [
        for (final c in list('categories'))
          CategorySales('${c['name'] ?? ''}', n(c['revenue'])),
      ],
      topShops: [
        for (final s in list('topShops'))
          TopShop('${s['sellerId'] ?? ''}', '${s['shopName'] ?? ''}',
              i(s['orders']), n(s['revenue'])),
      ],
      nextFestival: NextFestival.fromJson(data['nextFestival']),
    );
  }
}

class _PeriodNotifier extends Notifier<AnalyticsPeriod> {
  @override
  AnalyticsPeriod build() => AnalyticsPeriod.month;

  void set(AnalyticsPeriod value) => state = value;
}

/// The period the dashboard is showing (kept while the app is open).
final analyticsPeriodProvider =
    NotifierProvider<_PeriodNotifier, AnalyticsPeriod>(_PeriodNotifier.new);

/// Analytics for a period; refreshed when orders change and every few
/// minutes.
final adminAnalyticsProvider = StreamProvider.autoDispose
    .family<AdminAnalytics, AnalyticsPeriod>((ref, period) {
  final api = ref.watch(apiClientProvider);
  return api.watch(
    {ApiTopics.orders, ApiTopics.users},
    () async => AdminAnalytics.fromJson(
        asJsonMap(
            await api.get('/admin/analytics', query: {'period': period.code})),
        period),
    pollEvery: const Duration(minutes: 5),
  );
});
