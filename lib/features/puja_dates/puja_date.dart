import 'package:nepali_utils/nepali_utils.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';

/// A family's own yearly puja day: a parent's shraddha, a birthday puja.
/// Kept as a Nepali calendar day; the next Gregorian dates are worked out
/// here (the server has no Nepali calendar) and sent with it.
class PujaDate {
  final String id;
  final String name;
  final String kind;
  final int bsMonth;
  final int bsDay;
  final DateTime? nextDate;

  const PujaDate({
    required this.id,
    required this.name,
    required this.kind,
    required this.bsMonth,
    required this.bsDay,
    this.nextDate,
  });

  static const kinds = [
    'shraddha',
    'barsik',
    'birthday',
    'anniversary',
    'other'
  ];

  factory PujaDate.fromJson(Map<String, dynamic> m) => PujaDate(
        id: m.str('id'),
        name: m.str('name'),
        kind: m.str('kind', 'other'),
        bsMonth: m.integer('bsMonth', 1),
        bsDay: m.integer('bsDay', 1),
        nextDate: m.date('nextDate'),
      );

  /// The puja planner list that fits this kind of day.
  String get plannerOccasion => switch (kind) {
        'shraddha' || 'barsik' => 'shraddha',
        'anniversary' => 'satyanarayan',
        _ => 'daily',
      };
}

/// The next [count] Gregorian dates (from [from], inclusive) of a yearly
/// Nepali calendar day. A day past the end of a short month falls on that
/// month's last day.
List<DateTime> nextOccurrences(int bsMonth, int bsDay,
    {DateTime? from, int count = 5}) {
  final start = from ?? DateTime.now();
  final today = DateTime(start.year, start.month, start.day);
  final out = <DateTime>[];
  var year = today.toNepaliDateTime().year - 1;
  while (out.length < count && year < NepaliDateTime.maxYear) {
    year++;
    final last = NepaliDateTime(year, bsMonth).totalDays;
    final ad =
        NepaliDateTime(year, bsMonth, bsDay > last ? last : bsDay).toDateTime();
    final day = DateTime(ad.year, ad.month, ad.day);
    if (!day.isBefore(today)) out.add(day);
  }
  return out;
}

/// `2083-01-05`-style dates for the API.
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
