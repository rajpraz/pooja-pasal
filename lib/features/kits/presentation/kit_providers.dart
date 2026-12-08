import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/kits/data/kit_remote_data_source.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';

final kitDataSourceProvider = Provider<KitRemoteDataSource>(
    (ref) => KitRemoteDataSource(ref.watch(apiClientProvider)));

/// Every active kit (home section, "All kits").
final kitsProvider = StreamProvider.autoDispose<List<PoojaKit>>(
    (ref) => ref.watch(kitDataSourceProvider).streamKits());

/// One shop's active kits, for its storefront.
final shopKitsProvider = StreamProvider.autoDispose
    .family<List<PoojaKit>, String>((ref, sellerId) =>
        ref.watch(kitDataSourceProvider).streamKits(sellerId: sellerId));

final kitProvider = StreamProvider.autoDispose.family<PoojaKit, String>(
    (ref, kitId) => ref.watch(kitDataSourceProvider).streamKit(kitId));

/// The signed-in seller's own kits, including inactive ones.
final myKitsProvider = StreamProvider.autoDispose<List<PoojaKit>>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(kitDataSourceProvider).streamMyKits();
});
