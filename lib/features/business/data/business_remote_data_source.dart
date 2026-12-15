import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/features/business/domain/counter_sale.dart';
import 'package:pooja_pasal/features/business/domain/sales_report.dart';
import 'package:pooja_pasal/features/business/domain/settlement.dart';
import 'package:pooja_pasal/features/business/domain/shop_coupon.dart';
import 'package:pooja_pasal/features/orders/domain/entities/order.dart';

/// The shop's business tools: coupons, counter sales and settlements.
class BusinessRemoteDataSource {
  BusinessRemoteDataSource(this._api);

  final ApiClient _api;

  // ---- Coupons ----

  Stream<List<ShopCoupon>> streamCoupons() => _api.watch(
        {ApiTopics.sellerCoupons},
        () async => asJsonList(await _api.get('/seller/coupons'))
            .map(ShopCoupon.fromJson)
            .toList(),
      );

  /// Creates when [coupon] has no id, else updates it.
  Future<void> saveCoupon(ShopCoupon coupon) async {
    if (coupon.id.isEmpty) {
      await _api.post('/seller/coupons', coupon.toJson());
    } else {
      await _api.put('/seller/coupons/${coupon.id}', coupon.toJson());
    }
    _api.notifyChanged(const [ApiTopics.sellerCoupons]);
  }

  Future<void> setCouponActive(String id, bool isActive) async {
    await _api.patch('/seller/coupons/$id/active', {'isActive': isActive});
    _api.notifyChanged(const [ApiTopics.sellerCoupons]);
  }

  Future<void> deleteCoupon(String id) async {
    await _api.delete('/seller/coupons/$id');
    _api.notifyChanged(const [ApiTopics.sellerCoupons]);
  }

  // ---- Counter sales ----

  Stream<CounterBook> streamCounterBook() => _api.watch(
        {ApiTopics.counterSales},
        () async {
          final payload = await _api.get('/seller/counter-sales');
          return CounterBook.fromJson(
              payload is Map<String, dynamic> ? payload : const {});
        },
      );

  Future<void> recordSale({
    required List<CounterLine> lines,
    required String paymentMethod,
    String customerName = '',
  }) async {
    await _api.post('/seller/counter-sales', {
      'items': lines.map((l) => l.toJson()).toList(),
      'paymentMethod': paymentMethod,
      if (customerName.isNotEmpty) 'customerName': customerName,
    });
    // Stock changed too.
    _api.notifyChanged(const [ApiTopics.counterSales, ApiTopics.products]);
  }

  Future<void> voidSale(String id) async {
    await _api.post('/seller/counter-sales/$id/void');
    _api.notifyChanged(const [ApiTopics.counterSales, ApiTopics.products]);
  }

  // ---- Bills and reports ----

  /// A link to the printable bill of one shop's part of an order.
  Future<String> orderBillUrl(String orderId, {String? sellerId}) async =>
      asJsonMap(await _api
              .get('/orders/$orderId/bill', query: {'sellerId': sellerId}))
          .str('url');

  /// Printable packing slip and address label for this shop's part.
  Future<String> packingSlipUrl(String orderId) async =>
      asJsonMap(await _api.get('/seller/orders/$orderId/packing-slip'))
          .str('url');

  Future<String> saleBillUrl(String saleId) async =>
      asJsonMap(await _api.get('/seller/counter-sales/$saleId/bill'))
          .str('url');

  Future<SalesReport> report(
          {required DateTime from,
          required DateTime to,
          String label = ''}) async =>
      SalesReport.fromJson(asJsonMap(await _api.get('/seller/reports', query: {
        'from': formatPujaDate(from),
        'to': formatPujaDate(to),
        'label': label,
      })));

  // ---- Settlements ----

  Stream<SettlementStatement> streamMyStatement() => _api.watch(
        {ApiTopics.settlements, ApiTopics.orders},
        () async => SettlementStatement.fromJson(
            asJsonMap(await _api.get('/seller/settlement'))),
      );

  Stream<List<ShopBalance>> streamBalances() => _api.watch(
        {ApiTopics.settlements, ApiTopics.orders},
        () async => asJsonList(await _api.get('/admin/settlements'))
            .map(ShopBalance.fromJson)
            .toList(),
      );

  Stream<SettlementStatement> streamStatement(String sellerId) => _api.watch(
        {ApiTopics.settlements, ApiTopics.orders},
        () async => SettlementStatement.fromJson(
            asJsonMap(await _api.get('/admin/settlements/$sellerId'))),
      );

  /// Spreadsheet link: every shop's balance, or one shop's statement.
  Future<String> settlementsCsvUrl({String? sellerId}) async =>
      asJsonMap(await _api.get('/admin/settlements/export',
              query: {if (sellerId != null) 'sellerId': sellerId}))
          .str('csvUrl');

  Future<void> recordPayout(
    String sellerId, {
    required bool toSeller,
    required double amount,
    required String method,
    String reference = '',
  }) async {
    await _api.post('/admin/settlements/$sellerId/payouts', {
      'direction': toSeller ? 'to_seller' : 'from_seller',
      'amount': amount,
      'method': method,
      if (reference.isNotEmpty) 'reference': reference,
    });
    _api.notifyChanged(const [ApiTopics.settlements]);
  }
}
