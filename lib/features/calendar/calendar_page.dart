import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/strings.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/utils/error_mapper.dart';
import 'package:pooja_pasal/core/widgets/feedback.dart';
import 'package:pooja_pasal/core/widgets/puja_glyph.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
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
      body: Refreshable(
          onRefresh: () => ref.refresh(calendarProvider.future),
          child: events.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                title: tr('Could not load the calendar'),
                error: e,
                onRetry: () => ref.invalidate(calendarProvider)),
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
                      leading: Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: PujaGlyphView.onColour(
                            event.isFestival
                                ? PujaGlyph.forFestival(event.name)
                                : PujaGlyph.moon,
                            size: 32),
                      ),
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
          )),
    );
  }
}

/// The next festival within two months, if any: Home's main message in a
/// festival season.
final nextFestivalProvider = Provider<CalendarEvent?>((ref) {
  final events = ref.watch(calendarProvider).value ?? const [];
  final today = DateTime.now();
  return events
      .where((e) => e.isFestival && e.daysFrom(today) <= 60)
      .firstOrNull;
});

/// Home's hero: the next festival within two months, counted down, with
/// one tap to shop for it. The app's reason to open it in a festival season.
class FestivalBanner extends ConsumerWidget {
  const FestivalBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(nextFestivalProvider);
    if (next == null) return const SizedBox.shrink();
    final today = DateTime.now();
    final days = next.daysFrom(today);
    const cream = Color(0xFFFFF3DC);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxl),
      child: Material(
        key: const ValueKey('festival-banner'),
        color: AppColors.brand,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(RouteNames.calendar),
          child: Stack(children: [
            // The festival's own drawing, faint behind the words.
            Positioned(
              right: -AppSpace.sm,
              bottom: -AppSpace.md,
              child: Opacity(
                opacity: 0.26,
                child: PujaGlyphView.onColour(PujaGlyph.forFestival(next.name),
                    size: 124),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Row(
                children: [
                  // The countdown.
                  Container(
                    width: 68,
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Column(
                      children: [
                        Text(
                            days <= 0
                                ? tr('Today')
                                : S.of(context).digits('$days'),
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: days <= 0
                                    ? AppText.subtitle
                                    : AppText.display,
                                height: 1.1,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                        if (days > 0)
                          Text(days == 1 ? tr('day') : tr('days'),
                              style: const TextStyle(
                                  fontSize: AppText.caption, color: cream)),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Coming up').toUpperCase(),
                            style: const TextStyle(
                                fontSize: AppText.caption,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFE0A030))),
                        const SizedBox(height: AppSpace.xxs),
                        Text(next.shownName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontFamily: AppText.headingFamily,
                                fontFamilyFallback: AppText.headingFallback,
                                fontSize: AppText.title,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                        Text(S.of(context).day(next.date),
                            style: const TextStyle(
                                fontSize: AppText.small, color: cream)),
                        const SizedBox(height: AppSpace.sm),
                        SizedBox(
                          height: 36,
                          child: FilledButton(
                            onPressed: () => _shopFor(context, next),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.brand,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.lg),
                              textStyle: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: AppText.bodySmall),
                            ),
                            child: Text(tr('Shop now')),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Today's date in both calendars, and the next vrat (Ekadashi, Purnima):
/// the daily reason to glance at Home. Tap for the full calendar.
class TodayStrip extends ConsumerWidget {
  const TodayStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final today = DateTime.now();
    final vrat = (ref.watch(calendarProvider).value ?? const [])
        .where((e) => !e.isFestival && e.daysFrom(today) >= 0)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      child: InkWell(
        key: const ValueKey('today-strip'),
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => context.push(RouteNames.calendar),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(
            children: [
              PujaGlyphView(PujaGlyph.sunRiver,
                  size: 22, color: colors.accentStrong, accent: colors.accent),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: S.of(context).day(today),
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: colors.text)),
                    if (vrat != null)
                      TextSpan(
                          text: '  ·  ${vrat.shownName} '
                              '${daysAwayLabel(vrat.daysFrom(today))}',
                          style: TextStyle(color: colors.muted)),
                  ]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: AppText.small),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: colors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
