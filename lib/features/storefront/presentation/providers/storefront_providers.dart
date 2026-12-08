import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/storefront/data/storefront_remote_data_source.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/festival.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/home_banner.dart';
import 'package:pooja_pasal/features/storefront/domain/entities/support_info.dart';

final storefrontDataSourceProvider = Provider<StorefrontRemoteDataSource>(
    (ref) => StorefrontRemoteDataSource(ref.watch(apiClientProvider)));

/// Active festival collections with product counts, in admin order.
final festivalsProvider = StreamProvider<List<Festival>>(
    (ref) => ref.watch(storefrontDataSourceProvider).streamFestivals());

/// Admin-only: every festival, including inactive ones.
final allFestivalsProvider = StreamProvider<List<Festival>>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(storefrontDataSourceProvider).streamAllFestivals();
});

final homeBannersProvider = StreamProvider<List<HomeBanner>>(
    (ref) => ref.watch(storefrontDataSourceProvider).streamHomeBanners());

final supportInfoProvider = StreamProvider<SupportInfo>(
    (ref) => ref.watch(storefrontDataSourceProvider).streamSupportInfo());

/// A festival by name from the loaded list (route params carry the name).
final festivalByNameProvider = Provider.family<Festival?, String>((ref, name) {
  final list = ref.watch(festivalsProvider).value ?? const <Festival>[];
  final key = name.toLowerCase();
  for (final f in list) {
    if (f.name.toLowerCase() == key) return f;
  }
  return null;
});
