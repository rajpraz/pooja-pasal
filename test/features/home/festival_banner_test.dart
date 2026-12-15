import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_theme.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/features/calendar/calendar_page.dart';

void main() {
  Future<void> pump(WidgetTester tester, List<CalendarEvent> events,
      {double width = 390}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(
              body: Padding(
                  padding: EdgeInsets.all(16), child: FestivalBanner()))),
      GoRoute(
          path: RouteNames.festivalCollection,
          builder: (_, s) =>
              Text('COLLECTION ${s.pathParameters['festival']}')),
      GoRoute(path: RouteNames.kits, builder: (_, __) => const Text('KITS')),
      GoRoute(path: RouteNames.calendar, builder: (_, __) => const Text('CAL')),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        calendarProvider.overrideWith((ref) => Stream.value(events)),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  DateTime inDays(int d) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(Duration(days: d));
  }

  testWidgets('counts down to the next festival and shops for it',
      (tester) async {
    await pump(tester, [
      CalendarEvent(
          id: '1', name: 'Tihar', date: inDays(12), festivalTag: 'Tihar'),
    ]);
    expect(find.byKey(const ValueKey('festival-banner')), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Tihar'), findsOneWidget);
    await tester.tap(find.text('Shop now'));
    await tester.pumpAndSettle();
    expect(find.text('COLLECTION Tihar'), findsOneWidget);
  });

  testWidgets('nothing within two months: no banner', (tester) async {
    await pump(tester, [
      CalendarEvent(id: '1', name: 'Dashain', date: inDays(90)),
    ]);
    expect(find.byKey(const ValueKey('festival-banner')), findsNothing);
  });

  testWidgets('fits a small phone with a long name', (tester) async {
    await pump(
        tester,
        [
          CalendarEvent(
              id: '1',
              name: 'Maha Shivaratri Puja Celebration',
              date: inDays(1)),
        ],
        width: 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('today shows both calendars and the next vrat', (tester) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        calendarProvider.overrideWith((ref) => Stream.value([
              CalendarEvent(
                  id: 'e', name: 'Ekadashi', kind: 'ekadashi', date: inDays(3)),
            ])),
      ],
      child: MaterialApp(
          theme: AppTheme.light(), home: const Scaffold(body: TodayStrip())),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ekadashi in 3 days'), findsOneWidget);
    // Both calendars: "Tue, 15 Dec 2026 (30 Mangsir 2083)".
    expect(find.textContaining(RegExp(r'\(\d+ \w+ \d{4}\)')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
