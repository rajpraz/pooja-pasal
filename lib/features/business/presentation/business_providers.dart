import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/business/data/business_remote_data_source.dart';
import 'package:pooja_pasal/features/business/domain/counter_sale.dart';
import 'package:pooja_pasal/features/business/domain/settlement.dart';
import 'package:pooja_pasal/features/business/domain/shop_coupon.dart';

final businessDataSourceProvider = Provider<BusinessRemoteDataSource>(
    (ref) => BusinessRemoteDataSource(ref.watch(apiClientProvider)));

final sellerCouponsProvider =
    StreamProvider.autoDispose<List<ShopCoupon>>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(businessDataSourceProvider).streamCoupons();
});

final counterBookProvider = StreamProvider.autoDispose<CounterBook>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(businessDataSourceProvider).streamCounterBook();
});

final myStatementProvider =
    StreamProvider.autoDispose<SettlementStatement>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(businessDataSourceProvider).streamMyStatement();
});

final shopBalancesProvider =
    StreamProvider.autoDispose<List<ShopBalance>>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(businessDataSourceProvider).streamBalances();
});

final shopStatementProvider = StreamProvider.autoDispose
    .family<SettlementStatement, String>((ref, sellerId) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(businessDataSourceProvider).streamStatement(sellerId);
});
