import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/features/auth/presentation/providers/auth_providers.dart';
import 'package:pooja_pasal/features/checkout/data/checkout_remote_data_source.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';

final checkoutRemoteProvider = Provider<CheckoutRemoteDataSource>(
    (ref) => CheckoutRemoteDataSource(ref.watch(apiClientProvider)));

/// What checkout prices with; overridden in tests.
final checkoutPricingProvider =
    Provider<CheckoutPricing>((ref) => ref.watch(checkoutRemoteProvider));

/// Delivery cities; empty (and the city picker hidden) if they can't load.
final citiesProvider = FutureProvider<List<String>>((ref) async {
  try {
    return await ref.watch(checkoutRemoteProvider).cities();
  } catch (_) {
    return const [];
  }
});

/// The cart page's totals, priced by the server.
final cartSummaryProvider = StreamProvider.autoDispose<CheckoutQuote>((ref) {
  if (!watchSignedIn(ref)) return const Stream.empty();
  return ref.watch(checkoutRemoteProvider).streamCartSummary();
});
