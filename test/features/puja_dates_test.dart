import 'package:flutter_test/flutter_test.dart';
import 'package:nepali_utils/nepali_utils.dart';
import 'package:pooja_pasal/features/puja_dates/puja_date.dart';

void main() {
  test('next occurrences are yearly, ascending and from today on', () {
    final from = DateTime(2026, 12, 15);
    final dates = nextOccurrences(9, 12, from: from);
    expect(dates, hasLength(5));
    for (final d in dates) {
      final bs = d.toNepaliDateTime();
      expect(bs.month, 9);
      expect(bs.day, 12);
      expect(d.isBefore(from), isFalse);
    }
    for (var i = 1; i < dates.length; i++) {
      expect(dates[i].isAfter(dates[i - 1]), isTrue);
    }
  });

  test('a day past a short month lands on its last day', () {
    final dates =
        nextOccurrences(12, 32, from: DateTime(2026, 12, 15), count: 2);
    for (final d in dates) {
      final bs = d.toNepaliDateTime();
      expect(bs.month, 12);
      expect(bs.day, NepaliDateTime(bs.year, 12).totalDays);
    }
  });

  test('planner occasion by kind', () {
    PujaDate kind(String k) =>
        PujaDate(id: '', name: '', kind: k, bsMonth: 1, bsDay: 1);
    expect(kind('barsik').plannerOccasion, 'shraddha');
    expect(kind('anniversary').plannerOccasion, 'satyanarayan');
    expect(kind('birthday').plannerOccasion, 'daily');
    expect(ymd(DateTime(2027, 3, 4)), '2027-03-04');
  });
}
