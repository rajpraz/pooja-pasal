import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';

/// A festival or Ekadashi on the shared calendar.
class CalendarEvent {
  final String id;
  final String name;
  final String nameNe;
  final DateTime date;

  /// `festival` or `ekadashi`.
  final String kind;

  /// Matches products' festival tag, to shop for it.
  final String festivalTag;
  final int reminderDays;

  const CalendarEvent({
    required this.id,
    required this.name,
    required this.date,
    this.nameNe = '',
    this.kind = 'festival',
    this.festivalTag = '',
    this.reminderDays = 10,
  });

  bool get isFestival => kind == 'festival';

  String get shownName => L10n.nepali && nameNe.isNotEmpty ? nameNe : name;

  int daysFrom(DateTime today) =>
      date.difference(DateTime(today.year, today.month, today.day)).inDays;

  factory CalendarEvent.fromJson(Map<String, dynamic> map) => CalendarEvent(
        id: map.str('id'),
        name: map.str('name'),
        nameNe: map.str('nameNe'),
        date: parsePujaDate(map.str('date')) ?? DateTime(2000),
        kind: map.str('kind', 'festival'),
        festivalTag: map.str('festivalTag'),
        reminderDays: map.integer('reminderDays', 10),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'nameNe': nameNe,
        'date': formatPujaDate(date),
        'kind': kind,
        'festivalTag': festivalTag,
        'reminderDays': reminderDays,
      };
}
