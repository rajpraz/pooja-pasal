import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/network/json_reader.dart';
import 'package:pooja_pasal/core/utils/formatters.dart';

/// A shop's own coupon (`/seller/coupons`). It discounts only that shop's
/// items, and the shop pays for it.
class ShopCoupon {
  final String id;
  final String code;

  /// 'percentage' or 'fixed'.
  final String type;
  final double value;
  final double minimumOrderAmount;
  final double? maximumDiscount;
  final int? usageLimit;
  final int usedCount;
  final DateTime? startDate;
  final DateTime? expiryDate;
  final bool isActive;

  const ShopCoupon({
    required this.id,
    required this.code,
    required this.type,
    required this.value,
    this.minimumOrderAmount = 0,
    this.maximumDiscount,
    this.usageLimit,
    this.usedCount = 0,
    this.startDate,
    this.expiryDate,
    this.isActive = true,
  });

  bool get isPercentage => type == 'percentage';

  bool isExpiredOn(DateTime now) => expiryDate?.isBefore(now) ?? false;

  /// "10% off · orders from Rs.500".
  String get terms => [
        isPercentage
            ? tr('{0}% off', [value.toStringAsFixed(0)])
            : tr('Rs.{0} off', [amount(value)]),
        if (minimumOrderAmount > 0)
          tr('orders from Rs.{0}', [amount(minimumOrderAmount)]),
        if (maximumDiscount != null)
          tr('up to Rs.{0}', [amount(maximumDiscount!)]),
      ].join(' · ');

  factory ShopCoupon.fromJson(Map<String, dynamic> map) => ShopCoupon(
        id: map.str('id'),
        code: map.str('code'),
        type: map.str('type', 'percentage'),
        value: map.dbl('value'),
        minimumOrderAmount: map.dbl('minimumOrderAmount'),
        maximumDiscount:
            map['maximumDiscount'] == null ? null : map.dbl('maximumDiscount'),
        usageLimit:
            map['usageLimit'] == null ? null : map.integer('usageLimit'),
        usedCount: map.integer('usedCount'),
        startDate: map.date('startDate'),
        expiryDate: map.date('expiryDate'),
        isActive: map.flag('isActive', true),
      );

  /// Body for `POST/PUT /seller/coupons`.
  Map<String, dynamic> toJson() => {
        'code': code,
        'type': type,
        'value': value,
        'minimumOrderAmount': minimumOrderAmount,
        'maximumDiscount': maximumDiscount,
        'usageLimit': usageLimit,
        'startDate': startDate?.toUtc().toIso8601String(),
        'expiryDate': expiryDate?.toUtc().toIso8601String(),
        'isActive': isActive,
      };
}
