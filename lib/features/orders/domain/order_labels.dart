import 'package:flutter/material.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';

/// Order and payment states in plain words, for buyers and sellers alike,
/// instead of the API's codes ("ESEWA • PROCESSING").

/// A short status name for chips: "Waiting", "Preparing", "On the way"...
String orderStatusLabel(String status, {bool pickup = false}) =>
    switch (status) {
      'pending' => tr('Waiting to confirm'),
      'confirmed' => tr('Confirmed'),
      'processing' => tr('Preparing'),
      'shipped' => pickup ? tr('Ready for pickup') : tr('On the way'),
      'delivered' => pickup ? tr('Collected') : tr('Delivered'),
      'cancelled' => tr('Cancelled'),
      'returned' => tr('Returned'),
      'refunded' => tr('Refunded'),
      _ => trCode(status),
    };

/// What the seller's button does next, as an instruction.
String orderAdvanceLabel(String next, {bool pickup = false}) => switch (next) {
      'confirmed' => tr('Confirm order'),
      'processing' => tr('Start preparing'),
      'shipped' =>
        pickup ? tr('Mark as ready for pickup') : tr('Mark as shipped'),
      'delivered' => pickup ? tr('Mark as collected') : tr('Mark as delivered'),
      _ => orderStatusLabel(next, pickup: pickup),
    };

/// "Morning 7–11" etc. for a delivery slot code.
String deliverySlotLabel(String slot) => switch (slot) {
      'morning' => tr('Morning 7–11'),
      'afternoon' => tr('Afternoon 11–3'),
      'evening' => tr('Evening 3–7'),
      _ => slot,
    };

/// One sentence for the buyer: where the order is and what happens next.
String orderStatusMessage(String status, {bool pickup = false}) =>
    switch (status) {
      'pending' => tr('The shop will confirm your order soon.'),
      'confirmed' || 'processing' => tr('The shop is preparing your order.'),
      'shipped' => pickup
          ? tr('Your order is ready. Collect it from the shop.')
          : tr('Your order is on its way to you.'),
      'delivered' => tr('Delivered. We hope your puja goes well.'),
      'cancelled' => tr('This order was cancelled.'),
      'returned' => tr('Your return has been requested.'),
      'refunded' => tr('This order has been refunded.'),
      _ => '',
    };

/// The colour that goes with a status: accent while it moves, green when
/// done, red when it stopped.
Color orderStatusTone(String status) => switch (status) {
      'delivered' => AppColors.success,
      'cancelled' || 'returned' || 'refunded' => AppColors.error,
      _ => AppColors.accentStrong,
    };

/// "Cash on delivery", "eSewa", "Khalti".
String paymentMethodLabel(String method) => switch (method) {
      'cod' => tr('Cash on delivery'),
      'esewa' => 'eSewa',
      'khalti' => 'Khalti',
      _ => trCode(method),
    };

/// Where the money is, for the method: "Paid", "Waiting for payment",
/// "Pay on delivery"...
String paymentStatusLabel(String method, String status) => switch (status) {
      'paid' => tr('Paid'),
      'refunded' => tr('Refunded'),
      'failed' => tr('Payment failed'),
      _ when method == 'cod' => tr('Pay on delivery'),
      _ => tr('Waiting for payment'),
    };

/// A small rounded label in a status colour.
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(label,
          maxLines: 1,
          style: TextStyle(
              color: color,
              fontSize: AppText.small,
              fontWeight: FontWeight.w600)),
    );
  }
}
