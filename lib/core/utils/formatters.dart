import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';

/// Groups digits the South Asian way: 1,23,456 (last three, then pairs).
String groupDigits(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  if (digits.length <= 3) return '${negative ? '-' : ''}$digits';
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${negative ? '-' : ''}${parts.join(',')},$last3';
}

/// An amount without the currency: `1,23,456`, or `1,234.50` when it has
/// paisa. For `tr('Rs.{0}', [amount(x)])`-style strings; [tr] turns the
/// digits Devanagari in Nepali.
String amount(num value) {
  final rounded = (value * 100).roundToDouble() / 100;
  final whole = rounded == rounded.roundToDouble();
  var text = groupDigits(rounded.truncate());
  if (!whole) {
    text += (rounded.abs() - rounded.abs().truncate())
        .toStringAsFixed(2)
        .substring(1);
  }
  return text;
}

/// `Rs.1,23,456` (paisa only when not whole), in Devanagari digits in Nepali.
String formatRs(num value) {
  final text = amount(value);
  return L10n.nepali ? 'रु.${toNepaliDigits(text)}' : 'Rs.$text';
}

/// The order number people see: the last eight characters of its id,
/// upper-cased. (Ids start with a timestamp, so orders placed close
/// together share their first characters; the end is random.)
String shortOrderId(String id) =>
    (id.length <= 8 ? id : id.substring(id.length - 8)).toUpperCase();

/// "Just now", "5m ago", "3h ago", "2d ago", then the date.
String timeAgo(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inMinutes < 1) return tr('Just now');
  if (diff.inHours < 1) return tr('{0}m ago', [diff.inMinutes]);
  if (diff.inDays < 1) return tr('{0}h ago', [diff.inHours]);
  if (diff.inDays < 7) return tr('{0}d ago', [diff.inDays]);
  final local = time.toLocal();
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final sameYear = local.year == (now ?? DateTime.now()).year;
  final text = sameYear
      ? '${local.day} ${months[local.month - 1]}'
      : '${local.day} ${months[local.month - 1]} ${local.year}';
  return L10n.nepali ? toNepaliDigits(text) : text;
}

/// A moment as people read it: `15 Dec, 10:05 AM` (with the year when it
/// isn't this one).
String formatMoment(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final t = time.toLocal();
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final year = t.year == (now ?? DateTime.now()).year ? '' : ' ${t.year}';
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final text = '${t.day} ${months[t.month - 1]}$year, '
      '$hour:${t.minute.toString().padLeft(2, '0')} '
      '${t.hour < 12 ? 'AM' : 'PM'}';
  return L10n.nepali ? toNepaliDigits(text) : text;
}

/// A count in the current script (१२ in Nepali).
String formatCount(num value) =>
    L10n.nepali ? toNepaliDigits('$value') : '$value';

/// Short amounts for chart axes: 950, 12K, 2.6L (lakh), 1.2Cr.
String formatCompact(num value) {
  final v = value.abs();
  String trim(double x) => x >= 10
      ? x.toStringAsFixed(0)
      : x.toStringAsFixed(1).replaceAll('.0', '');
  final text = v < 1000
      ? v.toStringAsFixed(0)
      : v < 100000
          ? '${trim(v / 1000)}K'
          : v < 10000000
              ? '${trim(v / 100000)}L'
              : '${trim(v / 10000000)}Cr';
  final signed = value < 0 ? '-$text' : text;
  return L10n.nepali ? toNepaliDigits(signed) : signed;
}
