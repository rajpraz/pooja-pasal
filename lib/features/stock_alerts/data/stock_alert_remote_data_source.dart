import 'package:pooja_pasal/core/network/api_client.dart';

/// "Notify me when it's back" requests for sold-out products. The API
/// sends a push + in-app notification on restock and then drops the
/// request, so the list only holds products the buyer is still waiting on.
class StockAlertRemoteDataSource {
  StockAlertRemoteDataSource(this._api);

  final ApiClient _api;

  /// Ids of products the signed-in buyer is waiting for.
  Stream<Set<String>> streamSubscribed() => _api.watch(
        {ApiTopics.stockAlerts, ApiTopics.notifications},
        () async {
          final payload = await _api.get('/stock-alerts');
          final data = payload is Map<String, dynamic> ? payload['data'] : null;
          return data is List ? data.whereType<String>().toSet() : <String>{};
        },
      );

  Future<void> subscribe(String productId) async {
    await _api.post('/products/$productId/stock-alert');
    _api.notifyChanged(const [ApiTopics.stockAlerts]);
  }

  Future<void> unsubscribe(String productId) async {
    await _api.delete('/products/$productId/stock-alert');
    _api.notifyChanged(const [ApiTopics.stockAlerts]);
  }
}
