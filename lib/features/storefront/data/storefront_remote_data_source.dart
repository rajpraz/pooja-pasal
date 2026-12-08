import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/home_banner.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/support_info.dart';

/// Admin-managed storefront content: festival collections, home banners
/// and the Help & Support page. Reads are public; writes are admin-only
/// (enforced by the API).
class StorefrontRemoteDataSource {
  StorefrontRemoteDataSource(this._api);

  final ApiClient _api;

  List<Festival> _festivals(dynamic payload) =>
      asJsonList(payload).map(Festival.fromJson).toList();

  Stream<List<Festival>> streamFestivals() => _api.watch(
      {ApiTopics.festivals, ApiTopics.products},
      () async => _festivals(await _api.get('/festivals')));

  /// Includes inactive festivals (the API only does so for staff).
  Stream<List<Festival>> streamAllFestivals() => _api.watch(
      {ApiTopics.festivals},
      () async =>
          _festivals(await _api.get('/festivals', query: {'all': true})));

  Future<void> saveFestival(Festival festival) async {
    if (festival.id.isEmpty) {
      await _api.post('/admin/festivals', festival.toJson());
    } else {
      await _api.put('/admin/festivals/${festival.id}', festival.toJson());
    }
    // A rename re-tags products too.
    _api.notifyChanged(const [ApiTopics.festivals, ApiTopics.products]);
  }

  Future<void> setFestivalActive(String id, bool isActive) async {
    await _api.patch('/admin/festivals/$id/active', {'isActive': isActive});
    _api.notifyChanged(const [ApiTopics.festivals]);
  }

  Stream<List<HomeBanner>> streamHomeBanners() =>
      _api.watch({ApiTopics.storefront}, () async {
        final payload = await _api.get('/settings/home-banners');
        final list =
            payload is Map<String, dynamic> ? payload['banners'] : null;
        return (list is List ? list : const <Object?>[])
            .whereType<Map<String, dynamic>>()
            .map(HomeBanner.fromJson)
            .where((b) => b.imageUrl.isNotEmpty)
            .toList();
      });

  Future<void> saveHomeBanners(List<HomeBanner> banners) async {
    await _api.put('/admin/settings/home-banners',
        {'banners': banners.map((b) => b.toJson()).toList()});
    _api.notifyChanged(const [ApiTopics.storefront]);
  }

  Stream<SupportInfo> streamSupportInfo() => _api.watch(
      {ApiTopics.storefront},
      () async =>
          SupportInfo.fromJson(asJsonMap(await _api.get('/settings/support'))));

  Future<void> saveSupportInfo(SupportInfo info) async {
    await _api.put('/admin/settings/support', info.toJson());
    _api.notifyChanged(const [ApiTopics.storefront]);
  }
}
