import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pooja_pasal/features/orders/presentation/providers/order_providers.dart';
import 'package:pooja_pasal/features/products/presentation/providers/product_providers.dart';
import 'package:pooja_pasal/features/seller/dashboard/domain/entities/seller_dashboard_stats.dart';

/// Derives dashboard stats purely from the two streams the dashboard
/// already watches (`sellerProductsProvider`, `sellerOrdersProvider`) — no
/// extra request. Recomputes whenever either source stream emits; cheap,
/// since both lists are already small per-seller sets held in memory by
/// their own providers.
///
/// "Sales" sums only this seller's own line items within each order (an
/// order can span multiple sellers — see OrderItem.sellerId). COD orders
/// count while pending (that revenue is real even before delivery-time
/// collection); khalti/esewa orders only count once `paymentStatus == 'paid'`
/// — an abandoned/failed online payment shouldn't inflate "sales". Any
/// `refunded`/`partially_refunded` paymentStatus is excluded regardless of
/// method, since that revenue was given back.
final sellerDashboardStatsProvider =
    Provider.family<AsyncValue<SellerDashboardStats>, String>((ref, sellerId) {
  final productsAsync = ref.watch(sellerProductsProvider(sellerId));
  final ordersAsync = ref.watch(sellerOrdersProvider(sellerId));

  if (productsAsync.isLoading || ordersAsync.isLoading) {
    return const AsyncLoading();
  }
  final error = productsAsync.error ?? ordersAsync.error;
  if (error != null) {
    return AsyncError(error,
        productsAsync.stackTrace ?? ordersAsync.stackTrace ?? StackTrace.empty);
  }

  final products = productsAsync.value ?? const [];
  final orders = ordersAsync.value ?? const [];
  final today = DateTime.now();

  var todaySales = 0.0;
  // Sales per day for the last 7 days, oldest first (index 6 is today).
  final lastWeek = List<double>.filled(7, 0);
  final todayStart = DateTime(today.year, today.month, today.day);
  var totalSales = 0.0;
  var pending = 0, confirmed = 0, shipped = 0, delivered = 0, dueSoon = 0;

  for (final order in orders) {
    if (order.urgencyOn(today).needsAttention) dueSoon++;
    switch (order.status) {
      case 'pending':
        pending++;
        break;
      case 'confirmed':
        confirmed++;
        break;
      case 'shipped':
        shipped++;
        break;
      case 'delivered':
        delivered++;
        break;
    }

    if (order.status == 'cancelled' ||
        order.status == 'returned' ||
        order.status == 'refunded') {
      continue;
    }
    if (order.paymentStatus == 'refunded' ||
        order.paymentStatus == 'partially_refunded') {
      continue;
    }
    final isOnlinePayment =
        order.paymentMethod == 'khalti' || order.paymentMethod == 'esewa';
    if (isOnlinePayment && order.paymentStatus != 'paid') continue;

    final myTotal = order.items
        .where((item) => item.sellerId == sellerId)
        .fold<double>(0, (sum, item) => sum + item.price * item.qty);
    totalSales += myTotal;

    final createdAt = order.createdAt;
    if (createdAt != null &&
        createdAt.year == today.year &&
        createdAt.month == today.month &&
        createdAt.day == today.day) {
      todaySales += myTotal;
    }
    if (createdAt != null) {
      final local = createdAt.toLocal();
      final daysAgo = todayStart
          .difference(DateTime(local.year, local.month, local.day))
          .inDays;
      if (daysAgo >= 0 && daysAgo < 7) lastWeek[6 - daysAgo] += myTotal;
    }
  }

  return AsyncData(SellerDashboardStats(
    totalProducts: products.length,
    lowStockProducts: products.where((p) => p.isLowStock).length,
    pendingOrders: pending,
    confirmedOrders: confirmed,
    shippedOrders: shipped,
    deliveredOrders: delivered,
    todaySales: todaySales,
    totalSales: totalSales,
    dueSoonOrders: dueSoon,
    restockRequests: products.fold(0, (sum, p) => sum + p.restockRequests),
    lastWeekSales: lastWeek,
  ));
});
