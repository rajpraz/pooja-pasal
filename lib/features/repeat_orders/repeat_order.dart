import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';

/// How often, as the API names it.
String frequencyLabel(String frequency) => switch (frequency) {
      'daily' => tr('Every day'),
      'weekly' => tr('Every week'),
      'monthly' => tr('Every month'),
      _ => tr('Every Ekadashi'),
    };

/// Items the buyer wants again and again, paid in cash each time.
class RepeatOrder {
  final String id;
  final String frequency;
  final DateTime? nextDate;
  final bool isActive;
  final String fulfilment;
  final String lastError;

  /// (name, qty, current price)
  final List<(String, int, double)> items;

  const RepeatOrder({
    required this.id,
    required this.frequency,
    this.nextDate,
    this.isActive = true,
    this.fulfilment = 'delivery',
    this.lastError = '',
    this.items = const [],
  });

  String get itemsLabel => items.map((i) => '${i.$2} × ${i.$1}').join(', ');

  double get itemsTotal => items.fold(0, (sum, i) => sum + i.$2 * i.$3);

  factory RepeatOrder.fromJson(Map<String, dynamic> map) => RepeatOrder(
        id: map.str('id'),
        frequency: map.str('frequency', 'weekly'),
        nextDate: parsePujaDate(map.str('nextDate')),
        isActive: map.flag('isActive', true),
        fulfilment: map.str('fulfilment', 'delivery'),
        lastError: map.str('lastError'),
        items: [
          for (final i in map.objects('items'))
            (i.str('name'), i.integer('qty', 1), i.dbl('price'))
        ],
      );
}

class RepeatOrderRemoteDataSource {
  RepeatOrderRemoteDataSource(this._api);

  final ApiClient _api;

  Stream<List<RepeatOrder>> stream() => _api.watch(
        {ApiTopics.repeatOrders},
        () async => asJsonList(await _api.get('/recurring-orders'))
            .map(RepeatOrder.fromJson)
            .toList(),
      );

  Future<void> create({
    required List<CartItem> items,
    required String frequency,
    required DateTime startDate,
    String fulfilment = 'delivery',
    String? addressId,
    String? city,
    String note = '',
  }) async {
    await _api.post('/recurring-orders', {
      'items':
          items.map((e) => {'productId': e.productId, 'qty': e.qty}).toList(),
      'frequency': frequency,
      'startDate': formatPujaDate(startDate),
      'fulfilment': fulfilment,
      if (addressId != null) 'addressId': addressId,
      if (city != null && city.isNotEmpty) 'city': city,
      if (note.isNotEmpty) 'note': note,
    });
    _api.notifyChanged(const [ApiTopics.repeatOrders]);
  }

  Future<void> setActive(String id, bool isActive) async {
    await _api.patch('/recurring-orders/$id/active', {'isActive': isActive});
    _api.notifyChanged(const [ApiTopics.repeatOrders]);
  }

  Future<void> delete(String id) async {
    await _api.delete('/recurring-orders/$id');
    _api.notifyChanged(const [ApiTopics.repeatOrders]);
  }
}

final repeatOrderDataSourceProvider = Provider<RepeatOrderRemoteDataSource>(
    (ref) => RepeatOrderRemoteDataSource(ref.watch(apiClientProvider)));

final repeatOrdersProvider =
    StreamProvider.autoDispose<List<RepeatOrder>>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(repeatOrderDataSourceProvider).stream();
});
