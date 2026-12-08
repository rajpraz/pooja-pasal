import 'package:nepali_utils/nepali_utils.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';

class SalesTotals {
  final int count;
  final double gross;
  final double discount;
  final double commission;
  final double delivery;
  final double net;

  const SalesTotals({
    this.count = 0,
    this.gross = 0,
    this.discount = 0,
    this.commission = 0,
    this.delivery = 0,
    this.net = 0,
  });

  factory SalesTotals.fromValue(Object? value) {
    final map =
        value is Map<String, dynamic> ? value : const <String, dynamic>{};
    return SalesTotals(
      count: map.integer('count'),
      gross: map.dbl('gross'),
      discount: map.dbl('discount'),
      commission: map.dbl('commission'),
      delivery: map.dbl('delivery'),
      net: map.dbl('net'),
    );
  }
}

/// A shop's sales for a period (`GET /seller/reports`).
class SalesReport {
  final SalesTotals online;
  final SalesTotals counter;
  final SalesTotals total;
  final List<(String, int, double)> topProducts;
  final String printUrl;
  final String csvUrl;

  const SalesReport({
    this.online = const SalesTotals(),
    this.counter = const SalesTotals(),
    this.total = const SalesTotals(),
    this.topProducts = const [],
    this.printUrl = '',
    this.csvUrl = '',
  });

  factory SalesReport.fromJson(Map<String, dynamic> map) => SalesReport(
        online: SalesTotals.fromValue(map['online']),
        counter: SalesTotals.fromValue(map['counter']),
        total: SalesTotals.fromValue(map['total']),
        topProducts: [
          for (final p in map.objects('topProducts'))
            (p.str('name'), p.integer('qty'), p.dbl('amount'))
        ],
        printUrl: map.str('printUrl'),
        csvUrl: map.str('csvUrl'),
      );
}

/// A month to report on, in the Nepali (BS) or English calendar.
class ReportMonth {
  final String label;
  final DateTime from;
  final DateTime to;

  const ReportMonth(this.label, this.from, this.to);

  /// The month containing [today] and the [count] − 1 before it.
  static List<ReportMonth> recent(DateTime today,
      {required bool bikramSambat, int count = 12}) {
    if (bikramSambat) {
      final now =
          DateTime(today.year, today.month, today.day).toNepaliDateTime();
      return [
        for (var back = 0; back < count; back++)
          _bs(now.year * 12 + now.month - 1 - back),
      ];
    }
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return [
      for (var back = 0; back < count; back++)
        () {
          final first = DateTime(today.year, today.month - back);
          return ReportMonth('${tr(months[first.month - 1])} ${first.year}',
              first, DateTime(first.year, first.month + 1, 0));
        }(),
    ];
  }

  /// [index] counts BS months from year 0.
  static ReportMonth _bs(int index) {
    final first = NepaliDateTime(index ~/ 12, index % 12 + 1);
    final next = NepaliDateTime((index + 1) ~/ 12, (index + 1) % 12 + 1);
    final to = next.toDateTime().subtract(const Duration(days: 1));
    return ReportMonth(first.format('MMMM y', Language.nepali),
        first.toDateTime(), DateTime(to.year, to.month, to.day));
  }
}
