import 'package:flutter_test/flutter_test.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/features/orders/domain/order_labels.dart';

void main() {
  test('statuses read as plain words, pickup-aware', () {
    expect(orderStatusLabel('pending'), 'Waiting to confirm');
    expect(orderStatusLabel('shipped'), 'On the way');
    expect(orderStatusLabel('shipped', pickup: true), 'Ready for pickup');
    expect(orderStatusMessage('shipped', pickup: true),
        'Your order is ready. Collect it from the shop.');
  });

  test('payment shows the method and where the money is', () {
    expect(paymentMethodLabel('cod'), 'Cash on delivery');
    expect(paymentMethodLabel('esewa'), 'eSewa');
    expect(paymentStatusLabel('cod', 'pending'), 'Pay on delivery');
    expect(paymentStatusLabel('esewa', 'processing'), 'Waiting for payment');
    expect(paymentStatusLabel('khalti', 'paid'), 'Paid');
  });

  test('green when done, red when stopped, accent while moving', () {
    expect(orderStatusTone('delivered'), AppColors.success);
    expect(orderStatusTone('cancelled'), AppColors.error);
    expect(orderStatusTone('shipped'), AppColors.accentStrong);
  });
}
