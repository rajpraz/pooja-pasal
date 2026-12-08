import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/features/business/domain/counter_sale.dart';
import 'package:pooja_pasal/features/business/domain/settlement.dart';
import 'package:pooja_pasal/features/business/domain/shop_coupon.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_quote.dart';
import 'package:pooja_pasal/features/checkout/domain/checkout_totals.dart';
import 'package:pooja_pasal/features/kits/domain/pooja_kit.dart';
import 'package:pooja_pasal/features/shops/domain/shop.dart';

void main() {
  test('a quote adds up the same way checkout shows it', () {
    final quote = CheckoutQuote.fromJson({
      'subtotal': 1000,
      'couponCode': 'BHANDAR5',
      'couponDiscount': 45,
      'bundleDiscount': 100,
      'deliveryFee': 60,
      'tax': 0,
      'total': 915,
      'pickupAvailable': true,
    });
    expect(CheckoutTotals.fromQuote(quote).total, quote.total);
  });

  test('the cart summary calls its kit discount "discount"', () {
    final summary = CheckoutQuote.fromJson(
        {'subtotal': 500, 'discount': 50, 'deliveryFee': 80, 'total': 530});
    expect(summary.bundleDiscount, 50);
    expect(summary.couponDiscount, 0);
  });

  test('a kit discount only counts once enough items are ticked', () {
    const kit = PoojaKit(
        id: 'k',
        name: 'Puja',
        items: [],
        discountPercent: 10,
        discountMinItems: 3);
    expect(kit.discountedPrice(1000, 2), 1000);
    expect(kit.discountedPrice(1000, 3), 900);
  });

  test('a shop on the default fee sends null so it stays on it', () {
    const shop = Shop(id: 's', shopName: 'Bhandar', deliveryFee: 80);
    expect(shop.toProfileJson()['deliveryFee'], isNull);
  });

  test('the counter book reads sales and takings', () {
    final book = CounterBook.fromJson({
      'data': [
        {
          'id': 'c1',
          'total': 180,
          'paymentMethod': 'qr',
          'voided': false,
          'items': [
            {'productId': 'p', 'name': 'Diya', 'price': 90, 'qty': 2}
          ],
        }
      ],
      'summary': {'counterSalesToday': 180, 'counterSalesMonth': 400},
    });
    expect(book.sales.single.itemsLabel, '2 × Diya');
    expect(book.today, 180);
    expect(book.month, 400);
  });

  test('a statement keeps the direction of each payment', () {
    final statement = SettlementStatement.fromJson({
      'sellerId': 's',
      'shopName': 'Bhandar',
      'summary': {'balance': -90, 'earnings': 960},
      'payouts': [
        {'id': '1', 'amount': -90, 'method': 'cash'}
      ],
      'entries': [
        {'orderId': 'o', 'collectedBy': 'seller', 'balanceChange': -90}
      ],
    });
    expect(statement.summary.balance, -90);
    expect(statement.payouts.single.toSeller, isFalse);
    expect(statement.entries.single.collectedBySeller, isTrue);
  });

  test('coupon terms read naturally', () {
    const coupon = ShopCoupon(
        id: '1',
        code: 'A',
        type: 'percentage',
        value: 5,
        minimumOrderAmount: 500);
    expect(coupon.terms, '5% off · orders from Rs.500');
  });
}
