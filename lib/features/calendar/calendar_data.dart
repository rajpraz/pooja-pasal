import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';

/// The festival calendar, and the account settings that go with it.
class CalendarRemoteDataSource {
  CalendarRemoteDataSource(this._api);

  final ApiClient _api;

  Stream<List<CalendarEvent>> streamUpcoming() => _api.watch(
        {ApiTopics.calendar},
        () async => asJsonList(await _api.get('/calendar'))
            .map(CalendarEvent.fromJson)
            .toList(),
      );

  /// Creates when [event] has no id, else updates it (admins only).
  Future<void> save(CalendarEvent event) async {
    if (event.id.isEmpty) {
      await _api.post('/admin/calendar', event.toJson());
    } else {
      await _api.put('/admin/calendar/${event.id}', event.toJson());
    }
    _api.notifyChanged(const [ApiTopics.calendar]);
  }

  Future<void> delete(String id) async {
    await _api.delete('/admin/calendar/$id');
    _api.notifyChanged(const [ApiTopics.calendar]);
  }

  Future<void> setFestivalReminders(bool on) async {
    await _api.patch('/auth/profile', {'festivalReminders': on});
    _api.notifyChanged(const [ApiTopics.profile]);
  }

  /// Notifications are written in this language.
  Future<void> setLanguage(String code) =>
      _api.patch('/auth/profile', {'language': code});
}

final calendarDataSourceProvider = Provider<CalendarRemoteDataSource>(
    (ref) => CalendarRemoteDataSource(ref.watch(apiClientProvider)));

final calendarProvider = StreamProvider.autoDispose<List<CalendarEvent>>(
    (ref) => ref.watch(calendarDataSourceProvider).streamUpcoming());
