import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// "Today", "Tomorrow" or "in 10 days".
String daysAwayLabel(int days) => days <= 0
    ? tr('Today')
    : days == 1
        ? tr('Tomorrow')
        : tr('in {0} days', [days]);

void _shopFor(BuildContext context, CalendarEvent event) =>
    context.push(event.festivalTag.isEmpty
        ? RouteNames.kits
        : RouteNames.festivalCollectionPath(event.festivalTag));

/// Coming festivals and Ekadashi with their Nepali dates.
class CalendarPage extends ConsumerWidget {
  const CalendarPage({super.key});

  Future<void> _setReminders(
      BuildContext context, WidgetRef ref, bool on) async {
    try {
      await ref.read(calendarDataSourceProvider).setFestivalReminders(on);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(calendarProvider);
    final user = ref.watch(currentUserDocProvider).value;
    final today = DateTime.now();
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Festival calendar'))),
      body: events.when(
        loading: () => const LoadingView(),
        error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
        data: (list) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (user != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Remind me before festivals')),
                value: user.festivalReminders,
                onChanged: (v) => _setReminders(context, ref, v),
              ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(tr('No dates on the calendar yet.'),
                    textAlign: TextAlign.center),
              ),
            for (final event in list)
              Card(
                child: ListTile(
                  leading: Icon(
                      event.isFestival
                          ? Icons.temple_hindu
                          : Icons.nightlight_outlined,
                      color: AppColors.accent),
                  title: Text(event.shownName,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${s.day(event.date)}\n${daysAwayLabel(event.daysFrom(today))}'),
                  isThreeLine: true,
                  trailing: event.isFestival
                      ? TextButton(
                          onPressed: () => _shopFor(context, event),
                          child: Text(tr('Shop')))
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Home page nudge for the next festival within a month.
class FestivalBanner extends ConsumerWidget {
  const FestivalBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(calendarProvider).value ?? const [];
    final today = DateTime.now();
    final next = events
        .where((e) => e.isFestival && e.daysFrom(today) <= 30)
        .firstOrNull;
    if (next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          key: const ValueKey('festival-banner'),
          onTap: () => context.push(RouteNames.calendar),
          leading: Icon(Icons.event, color: AppColors.accent),
          title: Text(
              '${next.shownName} · ${daysAwayLabel(next.daysFrom(today))}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(S.of(context).day(next.date)),
          trailing: TextButton(
              onPressed: () => _shopFor(context, next),
              child: Text(tr('Shop'))),
        ),
      ),
    );
  }
}
