/// Pure aggregation over already-fetched seller product/order streams —
/// no extra request.
class SellerDashboardStats {
  final int totalProducts;
  final int lowStockProducts;
  final int pendingOrders;
  final int confirmedOrders;
  final int shippedOrders;
  final int deliveredOrders;
  final double todaySales;
  final double totalSales;

  /// Open orders whose puja date is within [PujaUrgency.dueSoonDays] days,
  /// today, or already past.
  final int dueSoonOrders;

  /// Buyers waiting for one of this seller's sold-out products.
  final int restockRequests;

  /// Sales on each of the last 7 days, oldest first (the last is today).
  final List<double> lastWeekSales;

  const SellerDashboardStats({
    this.totalProducts = 0,
    this.lowStockProducts = 0,
    this.pendingOrders = 0,
    this.confirmedOrders = 0,
    this.shippedOrders = 0,
    this.deliveredOrders = 0,
    this.todaySales = 0,
    this.totalSales = 0,
    this.dueSoonOrders = 0,
    this.restockRequests = 0,
    this.lastWeekSales = const [0, 0, 0, 0, 0, 0, 0],
  });
}
