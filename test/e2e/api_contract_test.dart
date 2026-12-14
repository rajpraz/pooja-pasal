// End-to-end contract test: drives the app's real data sources against a
// running Laravel API seeded with `php artisan migrate:fresh --seed`.
//
// Skipped unless API_E2E_BASE_URL is set, e.g.
//   API_E2E_BASE_URL=http://127.0.0.1:8000/api flutter test test/e2e
//
// It mutates data (orders, cart, applications), so point it at a throwaway
// database, never production.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pooja_pasal/core/errors/app_exception.dart';
import 'package:pooja_pasal/core/network/api_client.dart';
import 'package:pooja_pasal/core/network/token_store.dart';
import 'package:pooja_pasal/features/addresses/data/datasources/address_remote_data_source.dart';
import 'package:pooja_pasal/features/addresses/domain/entities/address.dart';
import 'package:pooja_pasal/features/admin/dashboard/data/datasources/admin_dashboard_data_source.dart';
import 'package:pooja_pasal/features/admin/sellers/data/datasources/admin_seller_remote_data_source.dart';
import 'package:pooja_pasal/features/admin/users/data/datasources/admin_user_remote_data_source.dart';
import 'package:pooja_pasal/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:pooja_pasal/features/business/data/business_remote_data_source.dart';
import 'package:pooja_pasal/features/business/domain/counter_sale.dart';
import 'package:pooja_pasal/features/business/domain/shop_coupon.dart';
import 'package:pooja_pasal/features/calendar/calendar_data.dart';
import 'package:pooja_pasal/features/calendar/calendar_event.dart';
import 'package:pooja_pasal/features/cart/data/datasources/cart_remote_data_source.dart';
import 'package:pooja_pasal/features/cart/domain/entities/cart_item.dart';
import 'package:pooja_pasal/features/categories/data/datasources/category_remote_data_source.dart';
import 'package:pooja_pasal/features/checkout/data/checkout_remote_data_source.dart';
import 'package:pooja_pasal/features/coupons/data/coupon_remote_data_source.dart';
import 'package:pooja_pasal/features/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:pooja_pasal/features/orders/data/datasources/order_remote_data_source.dart';
import 'package:pooja_pasal/features/payments/data/datasources/payment_remote_data_source.dart';
import 'package:pooja_pasal/features/products/data/datasources/product_remote_data_source.dart';
import 'package:pooja_pasal/features/products/domain/entities/product_sort.dart';
import 'package:pooja_pasal/features/repeat_orders/repeat_order.dart';
import 'package:pooja_pasal/features/reviews/data/datasources/review_remote_data_source.dart';
import 'package:pooja_pasal/features/shops/data/shop_remote_data_source.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';
import 'package:pooja_pasal/features/wishlist/data/datasources/wishlist_remote_data_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _baseUrl = Platform.environment['API_E2E_BASE_URL'] ?? '';

/// One signed-in user with their own token.
class _Actor {
  _Actor._(this.api, this.auth);

  final ApiClient api;
  final AuthRemoteDataSource auth;

  String get uid => auth.currentUser!.uid;

  static Future<_Actor> signIn(String email) async {
    final api = ApiClient(baseUrl: _baseUrl, tokenStore: _MemoryTokenStore());
    final auth = AuthRemoteDataSource(api);
    await auth.signIn(email: email, password: 'password123');
    return _Actor._(api, auth);
  }
}

/// Keeps each actor's token separate (the real store is one per device).
class _MemoryTokenStore extends TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token, {bool persist = true}) async =>
      _token = token;

  @override
  Future<void> clear() async => _token = null;
}

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  test('buyer, seller and admin flows against the live API', () async {
    final buyer = await _Actor.signIn('buyer@poojapasal.test');
    final seller = await _Actor.signIn('seller@poojapasal.test');
    final admin = await _Actor.signIn('admin@poojapasal.test');

    // Profiles parse with the right roles.
    expect((await buyer.auth.getUserDoc(buyer.uid))!.role, 'buyer');
    expect((await seller.auth.getUserDoc(seller.uid))!.isSeller, isTrue);
    expect((await admin.auth.getUserDoc(buyer.uid))!.email,
        'buyer@poojapasal.test');

    // Catalog.
    final categories = await CategoryRemoteDataSource(buyer.api)
        .streamActiveCategories()
        .first;
    expect(categories, isNotEmpty);
    final products = ProductRemoteDataSource(buyer.api);
    final page = await products.fetchActiveProductsPage(
        limit: 5, sort: ProductSort.priceLowToHigh);
    expect(page.items, hasLength(5));
    expect(page.items.first.price, lessThanOrEqualTo(page.items.last.price));
    expect(page.cursor, 2);
    final all = await products.streamActiveProducts().first;
    expect(all.length, greaterThanOrEqualTo(page.items.length));
    final sellerProducts = await ProductRemoteDataSource(seller.api)
        .streamSellerProducts(seller.uid)
        .first;
    final product =
        sellerProducts.firstWhere((p) => p.isActive && p.stock >= 3);
    expect((await products.getProduct(product.id))!.sellerName, isNotEmpty);
    expect(await products.getProduct('00000000-0000-0000-0000-000000000000'),
        isNull);
    expect(await products.search(product.name.split(' ').first), isNotEmpty);

    // Wishlist toggles.
    final wishlist = WishlistRemoteDataSource(buyer.api);
    final saved = await wishlist.toggle(buyer.uid, product.id);
    expect(
        (await wishlist.streamWishlist(buyer.uid).first)
            .any((w) => w.productId == product.id),
        saved);
    await wishlist.toggle(buyer.uid, product.id);

    // Cart and address.
    final cart = CartRemoteDataSource(buyer.api);
    await cart.clearCart(buyer.uid);
    await cart.addToCart(buyer.uid, product, qty: 2);
    final lines = await cart.streamCart(buyer.uid).first;
    expect(lines.single.qty, 2);
    expect(lines.single.price, product.price);
    final addresses = AddressRemoteDataSource(buyer.api);
    await addresses.add(
        buyer.uid,
        const Address(
            label: 'Home',
            recipientName: 'E2E Buyer',
            phone: '9800000000',
            fullAddress: 'Thamel'));
    final address = (await addresses.streamAddresses(buyer.uid).first).first;

    // Coupon preview (seeded DASHAIN10).
    final quote =
        await CouponRemoteDataSource(buyer.api).validate('dashain10', 2000);
    expect(quote.discount, greaterThan(0));

    // The server's quote uses the shop's own delivery terms.
    final pricing = CheckoutRemoteDataSource(buyer.api);
    final priced = await pricing.quote(items: lines);
    final shop = await ShopRemoteDataSource(buyer.api)
        .streamShop(product.sellerId)
        .first;
    final subtotal = product.price * 2;
    final fee =
        shop.freeDeliveryThreshold > 0 && subtotal >= shop.freeDeliveryThreshold
            ? 0
            : shop.deliveryFee;
    expect(priced.total, subtotal + fee);
    expect(priced.shops.single.sellerId, seller.uid);
    expect(shop.offersPickup, isTrue);
    expect((await pricing.quote(items: lines, fulfilment: 'pickup')).total,
        subtotal);
    expect(await cart.streamCart(buyer.uid).first, isNotEmpty);
    expect((await pricing.streamCartSummary().first).total, priced.total);

    // Checkout with COD; the server prices the order.
    final orders =
        OrderRemoteDataSource(buyer.api, currentUid: () => buyer.uid);
    final created = await orders.createOrder(
      items: lines,
      shippingAddress: address.formatted,
      paymentMethod: 'cod',
      idempotencyKey: 'e2e-${DateTime.now().microsecondsSinceEpoch}',
    );
    expect(created.totalAmount, priced.total);
    expect(await cart.streamCart(buyer.uid).first, isEmpty);
    final placed = (await orders.streamOrder(created.orderId).first)!;
    expect(placed.status, 'pending');
    expect(placed.items.single.qty, 2);
    expect((await orders.streamBuyerOrders(buyer.uid).first).first.id,
        created.orderId);

    // A buyer can't move their order forward.
    await expectLater(
      orders.updateOrderStatus(orderId: created.orderId, status: 'confirmed'),
      throwsA(isA<AppFunctionException>()),
    );

    // The seller fulfils it and confirms the cash.
    final sellerOrders =
        OrderRemoteDataSource(seller.api, currentUid: () => seller.uid);
    expect(
        (await sellerOrders.streamSellerOrders(seller.uid).first)
            .map((o) => o.id),
        contains(created.orderId));
    for (final status in ['confirmed', 'processing', 'shipped', 'delivered']) {
      await sellerOrders.updateOrderStatus(
          orderId: created.orderId, status: status);
    }
    await PaymentRemoteDataSource(seller.api)
        .confirmCodPayment(created.orderId);
    final delivered = (await orders.streamOrder(created.orderId).first)!;
    expect(delivered.status, 'delivered');
    expect(delivered.paymentStatus, 'paid');
    expect(delivered.statusHistory.map((e) => e.status),
        containsAll(['pending', 'delivered']));

    // The shop's statement counts the delivered order: it holds the cash.
    final sellerBusiness = BusinessRemoteDataSource(seller.api);
    final statement = await sellerBusiness.streamMyStatement().first;
    final entry =
        statement.entries.firstWhere((e) => e.orderId == created.orderId);
    expect(entry.collectedBySeller, isTrue);
    expect(entry.balanceChange, lessThan(0));

    // The admin records the shop paying its commission.
    final adminBusiness = BusinessRemoteDataSource(admin.api);
    final before =
        (await adminBusiness.streamStatement(seller.uid).first).summary;
    await adminBusiness.recordPayout(seller.uid,
        toSeller: false, amount: 10, method: 'cash', reference: 'e2e');
    final after =
        (await adminBusiness.streamStatement(seller.uid).first).summary;
    expect(after.balance, closeTo(before.balance + 10, 0.001));
    expect((await adminBusiness.streamBalances().first).map((b) => b.sellerId),
        contains(seller.uid));

    // A counter sale takes stock; voiding puts it back.
    Future<int> stock() async =>
        (await ProductRemoteDataSource(seller.api).getProduct(product.id))!
            .stock;
    final stockBefore = await stock();
    await sellerBusiness.recordSale(lines: [
      CounterLine(productId: product.id, name: product.name, price: 99)
    ], paymentMethod: 'qr');
    expect(await stock(), stockBefore - 1);
    final book = await sellerBusiness.streamCounterBook().first;
    expect(book.sales.first.total, 99);
    expect(book.today, greaterThanOrEqualTo(99));
    await sellerBusiness.voidSale(book.sales.first.id);
    expect(await stock(), stockBefore);

    // A shop coupon created in the app works at checkout.
    final code = 'E2E${DateTime.now().millisecondsSinceEpoch % 1000000}';
    await sellerBusiness.saveCoupon(ShopCoupon(
        id: '',
        code: code,
        type: 'fixed',
        value: 25,
        startDate: DateTime.now().subtract(const Duration(days: 1)),
        expiryDate: DateTime.now().add(const Duration(days: 7))));
    final coupon = (await sellerBusiness.streamCoupons().first)
        .firstWhere((c) => c.code == code);
    expect((await pricing.quote(items: lines, couponCode: code)).couponDiscount,
        25);
    await sellerBusiness.setCouponActive(coupon.id, false);
    await expectLater(pricing.quote(items: lines, couponCode: code),
        throwsA(isA<AppFunctionException>()));
    await sellerBusiness.deleteCoupon(coupon.id);

    // A pickup order needs no address.
    final pickup = await orders.createOrder(
      items: lines,
      shippingAddress: '',
      paymentMethod: 'cod',
      fulfilment: 'pickup',
      idempotencyKey: 'e2e-pickup-${DateTime.now().microsecondsSinceEpoch}',
    );
    final collected = (await orders.streamOrder(pickup.orderId).first)!;
    expect(collected.isPickup, isTrue);
    expect(collected.totalAmount, subtotal);

    // Bills and the shop's report are real pages behind signed links.
    final billUrl =
        await BusinessRemoteDataSource(buyer.api).orderBillUrl(created.orderId);
    final bill = await http.get(Uri.parse(billUrl));
    expect(bill.statusCode, 200);
    expect(bill.body, contains(product.name.split(' ').first));
    expect(
        (await http.get(Uri.parse(billUrl.split('?').first))).statusCode, 403);
    final today = DateTime.now();
    final report = await sellerBusiness.report(
        from: today.subtract(const Duration(days: 1)), to: today);
    expect(report.online.count, greaterThan(0));
    expect((await http.get(Uri.parse(report.csvUrl))).statusCode, 200);
    expect((await http.get(Uri.parse(report.printUrl))).statusCode, 200);

    // Delivery areas reach the checkout quote.
    expect(await pricing.cities(), contains('Pokhara'));
    final shopData = ShopRemoteDataSource(seller.api);
    final mine = await shopData.streamMyShop().first;
    Future<void> deliverTo(List<String> areas) => shopData.updateMyShop(Shop(
        id: mine.id,
        shopName: mine.shopName,
        address: mine.address,
        usesDefaultDelivery: mine.usesDefaultDelivery,
        deliveryFee: mine.deliveryFee,
        freeDeliveryThreshold: mine.freeDeliveryThreshold,
        offersPickup: mine.offersPickup,
        deliveryAreas: areas));
    await deliverTo(['Kathmandu']);
    expect((await pricing.quote(items: lines)).needsCity, isTrue);
    expect(
        (await pricing.quote(items: lines, city: 'Pokhara'))
            .shops
            .single
            .deliversHere,
        isFalse);
    await deliverTo([]);

    // The calendar, and a repeat order that can be paused and deleted.
    final adminCalendar = CalendarRemoteDataSource(admin.api);
    final eventDay = DateTime(today.year, today.month, today.day + 5);
    await adminCalendar.save(CalendarEvent(
        id: '', name: 'E2E Ekadashi', date: eventDay, kind: 'ekadashi'));
    final event =
        (await CalendarRemoteDataSource(buyer.api).streamUpcoming().first)
            .firstWhere((e) => e.name == 'E2E Ekadashi');
    final repeats = RepeatOrderRemoteDataSource(buyer.api);
    await repeats.create(
        items: lines,
        frequency: 'ekadashi',
        startDate: DateTime(today.year, today.month, today.day + 2),
        addressId: address.id);
    final repeat = (await repeats.stream().first).first;
    expect(repeat.nextDate, event.date);
    await repeats.setActive(repeat.id, false);
    expect((await repeats.stream().first).first.isActive, isFalse);
    await repeats.delete(repeat.id);
    await adminCalendar.delete(event.id);

    // The buyer reviews it once.
    final reviews = ReviewRemoteDataSource(buyer.api);
    final existing = await reviews.streamReviewsForProduct(product.id).first;
    if (!existing.any((r) => r.buyerId == buyer.uid)) {
      await reviews.createReview(
          productId: product.id,
          orderId: created.orderId,
          rating: 5,
          text: 'Lovely');
      expect(
          (await reviews.streamReviewsForProduct(product.id).first)
              .first
              .buyerName,
          isNotEmpty);
    }

    // The buyer returns it; the admin records the refund and the buyer
    // hears about it.
    await orders.updateOrderStatus(
        orderId: created.orderId, status: 'returned', note: 'Arrived damaged');
    final returned = (await orders.streamOrder(created.orderId).first)!;
    expect(returned.status, 'returned');
    expect(returned.statusHistory.last.note, 'Arrived damaged');
    await OrderRemoteDataSource(admin.api, currentUid: () => admin.uid)
        .updatePaymentStatus(
            orderId: created.orderId, paymentStatus: 'refunded');
    expect((await orders.streamOrder(created.orderId).first)!.paymentStatus,
        'refunded');
    final refundNotes = await NotificationRemoteDataSource(buyer.api)
        .streamNotifications(buyer.uid)
        .first;
    expect(refundNotes.map((n) => n.type), contains('payment_refunded'));

    // Notifications reached both sides.
    final buyerNotes = await NotificationRemoteDataSource(buyer.api)
        .streamNotifications(buyer.uid)
        .first;
    expect(buyerNotes.map((n) => n.type), contains('order_placed'));
    final sellerNotes = await NotificationRemoteDataSource(seller.api)
        .streamNotifications(seller.uid)
        .first;
    expect(sellerNotes.map((n) => n.type), contains('seller_new_order'));

    // Admin views.
    final stats = await AdminDashboardDataSource(admin.api).fetchStats();
    expect(stats.totalOrders, greaterThan(0));
    expect(await AdminUserRemoteDataSource(admin.api).streamUsers().first,
        isNotEmpty);
    final allOrders =
        await OrderRemoteDataSource(admin.api, currentUid: () => admin.uid)
            .streamAllOrders()
            .first;
    expect(allOrders.map((o) => o.id), contains(created.orderId));
    final adminSellers = AdminSellerRemoteDataSource(admin.api);
    expect(await adminSellers.streamSellers().first, isNotEmpty);

    // A pending seller application can be approved once.
    final pending = await adminSellers.streamPendingApplications().first;
    if (pending.isNotEmpty) {
      await adminSellers.approveApplication(pending.first.uid);
      await expectLater(adminSellers.approveApplication(pending.first.uid),
          throwsA(isA<AppFunctionException>()));
    }

    // Non-admins are refused admin data.
    await expectLater(
        AdminDashboardDataSource(buyer.api).fetchStats(),
        throwsA(isA<AppFunctionException>()
            .having((e) => e.code, 'code', 'permission-denied')));

    // Signing out revokes the token.
    await buyer.auth.signOut();
    expect(buyer.auth.currentUser, isNull);
  },
      skip: _baseUrl.isEmpty
          ? 'Set API_E2E_BASE_URL to run against a live API'
          : false);

  test('fingerprint login: a device token signs in, and revoking stops it',
      () async {
    final buyer = await _Actor.signIn('buyer@poojapasal.test');
    final token = await buyer.auth.issueDeviceLogin();
    expect(token, contains('|'));

    // A fresh phone with only the device token.
    final phone = AuthRemoteDataSource(
        ApiClient(baseUrl: _baseUrl, tokenStore: _MemoryTokenStore()));
    await phone.signInWithDeviceToken(token);
    expect(phone.currentUser?.uid, buyer.uid);

    await buyer.auth.revokeDeviceLogin(token);
    final again = AuthRemoteDataSource(
        ApiClient(baseUrl: _baseUrl, tokenStore: _MemoryTokenStore()));
    await expectLater(
        again.signInWithDeviceToken(token),
        throwsA(isA<AuthException>()
            .having((e) => e.code, 'code', 'device-login-revoked')));
  },
      skip: _baseUrl.isEmpty
          ? 'Set API_E2E_BASE_URL to run against a live API'
          : false);

  test('eSewa checkout gets signed form fields from the API', () async {
    final buyer = await _Actor.signIn('buyer@poojapasal.test');
    final product =
        (await ProductRemoteDataSource(buyer.api).streamActiveProducts().first)
            .firstWhere((p) => p.stock > 0);
    final payments = PaymentRemoteDataSource(buyer.api);
    if (!(await payments.availableMethods()).contains('esewa')) return;

    final created =
        await OrderRemoteDataSource(buyer.api, currentUid: () => buyer.uid)
            .createOrder(
      items: [
        CartItem(
            productId: product.id,
            name: product.name,
            price: product.price,
            qty: 1,
            image: '',
            sellerId: product.sellerId)
      ],
      shippingAddress: 'E2E, Kathmandu, 9800000000',
      paymentMethod: 'esewa',
      idempotencyKey: 'e2e-esewa-${DateTime.now().microsecondsSinceEpoch}',
    );
    final fields = await payments.initiateEsewa(created.orderId);
    expect(fields.formUrl, startsWith('https://'));
    expect(fields.totalAmount, created.totalAmount.toStringAsFixed(2));
    expect(fields.signature, isNotEmpty);
    expect(fields.successUrl, contains('/payments/esewa/success'));
    expect(fields.failureUrl, contains('/failure'));
  },
      skip: _baseUrl.isEmpty
          ? 'Set API_E2E_BASE_URL to run against a live API'
          : false);
}
